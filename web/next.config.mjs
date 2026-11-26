/** Статический экспорт: сайт целиком в браузере, хостится на Firebase Hosting (Spark). */
const nextConfig = {
  output: 'export',
  trailingSlash: true,
  images: { unoptimized: true },
};
export default nextConfig;
