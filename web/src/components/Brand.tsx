import Link from 'next/link';
import Icon from './Icon';

export default function Brand({ href = '/' }: { href?: string }) {
  return (
    <Link href={href} className="brand" aria-label="KidLink, на главную">
      <span className="logo"><Icon name="heart" size={20} strokeWidth={2.2} /></span>
      KidLink
    </Link>
  );
}
