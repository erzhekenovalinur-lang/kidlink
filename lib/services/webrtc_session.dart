import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../core/config.dart';

/// Общая часть: PeerConnection + обмен ICE-кандидатами через Firestore.
/// Аудио идёт от ребёнка к родителю напрямую (или через TURN),
/// шифруется DTLS-SRTP, на сервер не попадает и нигде не записывается.
abstract class _AudioSessionBase {
  _AudioSessionBase(this.sessionId);

  final String sessionId;

  /// connecting | connected | reconnecting | failed | closed
  final ValueNotifier<String> connection = ValueNotifier('connecting');

  /// Вызывается при необратимой потере связи или доступа. Аргумент: причина.
  void Function(String reason)? onFatal;

  RTCPeerConnection? _pc;
  final List<StreamSubscription<dynamic>> _subs = [];
  final List<RTCIceCandidate> _pendingRemote = [];
  bool _remoteSet = false;
  bool _disposed = false;
  Timer? _disconnectTimer;

  DocumentReference<Map<String, dynamic>> get sessionRef =>
      FirebaseFirestore.instance.collection('sessions').doc(sessionId);

  Future<void> _createPc(String localCol, String remoteCol) async {
    final pc = await createPeerConnection({
      'iceServers': iceServers,
      'sdpSemantics': 'unified-plan',
    });
    _pc = pc;

    pc.onIceCandidate = (RTCIceCandidate c) {
      if (c.candidate == null || _disposed) return;
      sessionRef.collection(localCol).add({
        'candidate': c.candidate,
        'sdpMid': c.sdpMid,
        'sdpMLineIndex': c.sdpMLineIndex,
      }).then((_) {}, onError: (Object _) {});
    };

    pc.onConnectionState = _onState;

    _subs.add(sessionRef.collection(remoteCol).snapshots().listen((snap) {
      for (final ch in snap.docChanges) {
        if (ch.type != DocumentChangeType.added) continue;
        final d = ch.doc.data();
        if (d == null) continue;
        final c = RTCIceCandidate(
          d['candidate'] as String?,
          d['sdpMid'] as String?,
          d['sdpMLineIndex'] as int?,
        );
        if (_remoteSet) {
          _pc?.addCandidate(c);
        } else {
          _pendingRemote.add(c);
        }
      }
    }));
  }

  Future<void> _flushRemote() async {
    _remoteSet = true;
    for (final c in List<RTCIceCandidate>.from(_pendingRemote)) {
      await _pc?.addCandidate(c);
    }
    _pendingRemote.clear();
  }

  void _onState(RTCPeerConnectionState s) {
    if (_disposed) return;
    switch (s) {
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        _disconnectTimer?.cancel();
        connection.value = 'connected';
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        connection.value = 'reconnecting';
        _disconnectTimer?.cancel();
        _disconnectTimer =
            Timer(disconnectGrace, () => onFatal?.call('connection_lost'));
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        connection.value = 'failed';
        onFatal?.call('connection_failed');
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
        connection.value = 'closed';
        break;
      default:
        break;
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _disconnectTimer?.cancel();
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    try {
      await _pc?.close();
    } catch (_) {}
    _pc = null;
    connection.value = 'closed';
  }
}

/// Телефон ребёнка: захватывает микрофон и отправляет offer.
class ChildAudioSession extends _AudioSessionBase {
  ChildAudioSession(super.sessionId);

  /// Родитель завершил сеанс (или он завершён иначе).
  void Function()? onRemoteEnded;

  MediaStream? _stream;
  bool _answerApplied = false;

  Future<void> start() async {
    _stream = await navigator.mediaDevices.getUserMedia({
      'audio': {
        'echoCancellation': true,
        'noiseSuppression': true,
        'autoGainControl': true,
      },
      'video': false,
    });

    await _createPc('childCandidates', 'parentCandidates');

    for (final t in _stream!.getAudioTracks()) {
      t.onEnded = () => onFatal?.call('mic_lost');
      await _pc!.addTrack(t, _stream!);
    }

    connection.addListener(() {
      if (connection.value == 'connected') {
        sessionRef.update({'status': 'active'}).catchError((Object _) {});
      }
    });

    final offer = await _pc!.createOffer();
    await _pc!.setLocalDescription(offer);
    await sessionRef.update({
      'offer': {'sdp': offer.sdp, 'type': offer.type},
      'status': 'accepted',
      // Отметка «ребёнок принял»: по ней история отличает сеанс от отменённого запроса.
      'acceptedAt': FieldValue.serverTimestamp(),
    });

    _subs.add(sessionRef.snapshots().listen((snap) async {
      final d = snap.data();
      if (d == null) return;
      final status = d['status'];
      if (status == 'ended' || status == 'declined') {
        onRemoteEnded?.call();
        return;
      }
      final answer = d['answer'];
      if (answer != null && !_answerApplied) {
        _answerApplied = true;
        final a = Map<String, dynamic>.from(answer as Map);
        await _pc?.setRemoteDescription(
            RTCSessionDescription(a['sdp'] as String?, a['type'] as String?));
        await _flushRemote();
      }
    }));
  }

  @override
  Future<void> dispose() async {
    final s = _stream;
    _stream = null;
    if (s != null) {
      for (final t in s.getTracks()) {
        try {
          await t.stop();
        } catch (_) {}
      }
      try {
        await s.dispose();
      } catch (_) {}
    }
    await super.dispose();
  }
}

/// Телефон родителя: принимает offer, отвечает answer, слушает звук.
class ParentAudioSession extends _AudioSessionBase {
  ParentAudioSession(super.sessionId);

  bool _offerHandled = false;
  bool speakerOn = true;

  Future<void> start() async {
    await _createPc('parentCandidates', 'childCandidates');

    _pc!.onTrack = (RTCTrackEvent e) {
      if (e.track.kind == 'audio') {
        e.track.enabled = true;
      }
    };

    connection.addListener(() {
      if (connection.value == 'connected') setSpeaker(speakerOn);
    });

    _subs.add(sessionRef.snapshots().listen((snap) async {
      final d = snap.data();
      if (d == null) return;
      final offer = d['offer'];
      if (offer != null && !_offerHandled) {
        _offerHandled = true;
        final o = Map<String, dynamic>.from(offer as Map);
        await _pc!.setRemoteDescription(
            RTCSessionDescription(o['sdp'] as String?, o['type'] as String?));
        await _flushRemote();
        final answer = await _pc!.createAnswer();
        await _pc!.setLocalDescription(answer);
        await sessionRef.update({
          'answer': {'sdp': answer.sdp, 'type': answer.type},
        });
      }
    }));
  }

  Future<void> setSpeaker(bool on) async {
    speakerOn = on;
    try {
      await Helper.setSpeakerphoneOn(on);
    } catch (_) {}
  }
}
