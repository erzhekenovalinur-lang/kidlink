package com.kidlink.kidlink

import android.content.Context
import org.tensorflow.lite.DataType
import org.tensorflow.lite.Interpreter
import java.io.FileNotFoundException
import java.nio.ByteBuffer
import java.nio.ByteOrder

class MonitorException(val code: String, message: String) : Exception(message)

/**
 * Обёртка над YAMNet (TFLite). Файлы кладутся в assets/models/ вручную
 * (tools/fetch_model.sh): yamnet.tflite и yamnet_class_map.csv.
 * Если файлов нет или формат неожиданный, бросается MonitorException:
 * приложение не изображает работу нейросети, мониторинг просто не запускается.
 */
class YamnetClassifier private constructor(
    private val interpreter: Interpreter,
    val labels: List<String>,
    val modelVersion: String,
    private val scoresOutput: Int,
    private val outputs: Map<Int, ByteBuffer>
) : AutoCloseable {

    private val input: ByteBuffer =
        ByteBuffer.allocateDirect(WINDOW * 4).order(ByteOrder.nativeOrder())
    private val scoresArray = FloatArray(labels.size)
    // Java-сигнатура ждёт Map<Integer, Object>: нужен именно Map<Int, Any>.
    private val outputsAny: MutableMap<Int, Any> = HashMap<Int, Any>().apply { putAll(outputs) }

    /** samples: ровно WINDOW значений в диапазоне [-1, 1], 16 кГц, моно. */
    @Synchronized
    fun classify(samples: FloatArray): FloatArray {
        require(samples.size == WINDOW) { "expected $WINDOW samples" }
        input.rewind()
        input.asFloatBuffer().put(samples)
        input.rewind()
        for (b in outputs.values) b.rewind()
        interpreter.runForMultipleInputsOutputs(arrayOf<Any>(input), outputsAny)
        val sb = outputs.getValue(scoresOutput)
        sb.rewind()
        sb.asFloatBuffer().get(scoresArray)
        return scoresArray
    }

    override fun close() {
        try { interpreter.close() } catch (_: Exception) {}
    }

    companion object {
        const val SAMPLE_RATE = 16000
        /** 0,975 с звука: размер входа YAMNet в TFLite. */
        const val WINDOW = 15600
        private const val MODEL_ASSET = "models/yamnet.tflite"
        private const val LABELS_ASSET = "models/yamnet_class_map.csv"

        fun load(ctx: Context): YamnetClassifier {
            val labels = loadLabels(ctx)

            val bytes: ByteArray = try {
                ctx.assets.open(MODEL_ASSET).use { it.readBytes() }
            } catch (e: FileNotFoundException) {
                throw MonitorException("model_missing", "нет $MODEL_ASSET")
            }
            val buf = ByteBuffer.allocateDirect(bytes.size).order(ByteOrder.nativeOrder())
            buf.put(bytes)
            buf.rewind()

            val options = Interpreter.Options().apply { setNumThreads(2) }
            val interpreter = try {
                Interpreter(buf, options)
            } catch (e: Exception) {
                throw MonitorException("model_bad_input", "не удалось загрузить модель: ${e.message}")
            }

            try {
                val inT = interpreter.getInputTensor(0)
                if (inT.dataType() != DataType.FLOAT32 || inT.numElements() != WINDOW) {
                    throw MonitorException(
                        "model_bad_input",
                        "вход модели ${inT.numElements()} значений, ожидалось $WINDOW (float32)"
                    )
                }
                var scoresIdx = -1
                val outs = HashMap<Int, ByteBuffer>()
                for (i in 0 until interpreter.outputTensorCount) {
                    val t = interpreter.getOutputTensor(i)
                    outs[i] = ByteBuffer.allocateDirect(t.numBytes()).order(ByteOrder.nativeOrder())
                    if (scoresIdx < 0 && t.dataType() == DataType.FLOAT32 && t.numElements() == labels.size) {
                        scoresIdx = i
                    }
                }
                if (scoresIdx < 0) {
                    throw MonitorException(
                        "model_bad_output",
                        "в модели нет выхода на ${labels.size} классов"
                    )
                }
                return YamnetClassifier(interpreter, labels, "yamnet:${bytes.size}", scoresIdx, outs)
            } catch (e: Exception) {
                try { interpreter.close() } catch (_: Exception) {}
                throw e
            }
        }

        private fun loadLabels(ctx: Context): List<String> {
            val text = try {
                ctx.assets.open(LABELS_ASSET).bufferedReader(Charsets.UTF_8).use { it.readText() }
            } catch (e: FileNotFoundException) {
                throw MonitorException("labels_missing", "нет $LABELS_ASSET")
            }
            val names = ArrayList<String>()
            for ((n, line) in text.lineSequence().withIndex()) {
                if (line.isBlank()) continue
                if (n == 0 && line.startsWith("index")) continue
                names.add(parseDisplayName(line))
            }
            if (names.isEmpty()) throw MonitorException("labels_missing", "пустой $LABELS_ASSET")
            return names
        }

        /** Строка вида `20,/m/07qz6j3,"Baby cry, infant cry"`: третье поле, возможно в кавычках. */
        internal fun parseDisplayName(line: String): String {
            val fields = ArrayList<String>()
            val sb = StringBuilder()
            var inQuotes = false
            for (ch in line) {
                when {
                    ch == '"' -> inQuotes = !inQuotes
                    ch == ',' && !inQuotes -> { fields.add(sb.toString()); sb.setLength(0) }
                    else -> sb.append(ch)
                }
            }
            fields.add(sb.toString())
            return (fields.getOrNull(2) ?: "").trim()
        }
    }
}
