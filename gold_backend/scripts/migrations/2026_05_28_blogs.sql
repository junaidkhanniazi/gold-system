-- 2026_05_28_blogs.sql
-- Blog Management — public SEO content surface managed from the admin panel.
-- Slug-keyed posts in markdown; status gates public visibility; publishedAt
-- backs sitemap <lastmod> and listing order.

CREATE TABLE IF NOT EXISTS blogs (
  id              INT PRIMARY KEY AUTO_INCREMENT,
  slug            VARCHAR(180) NOT NULL UNIQUE,
  title           VARCHAR(220) NOT NULL,
  excerpt         VARCHAR(320) NULL,
  content         MEDIUMTEXT   NOT NULL,
  coverImage      VARCHAR(512) NULL,
  coverImageAlt   VARCHAR(220) NULL,
  seoTitle        VARCHAR(180) NULL,
  seoDescription  VARCHAR(320) NULL,
  focusKeyword    VARCHAR(120) NULL,
  tags            VARCHAR(320) NULL,
  authorName      VARCHAR(120) NOT NULL DEFAULT 'GOFTECH Editorial',
  status          ENUM('draft','published') NOT NULL DEFAULT 'draft',
  readingMinutes  INT NOT NULL DEFAULT 1,
  viewCount       INT NOT NULL DEFAULT 0,
  publishedAt     TIMESTAMP NULL,
  createdOn       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedOn       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_blogs_status_publishedAt (status, publishedAt),
  INDEX idx_blogs_slug (slug)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
