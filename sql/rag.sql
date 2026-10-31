CREATE TABLE IF NOT EXISTS `knowledge_document` (
  `id` BIGINT PRIMARY KEY AUTO_INCREMENT,
  `title` VARCHAR(200) NOT NULL,
  `filename` VARCHAR(255) NOT NULL,
  `source_type` VARCHAR(20) NOT NULL,
  `sha256` CHAR(64) NOT NULL,
  `raw_content` MEDIUMTEXT NOT NULL,
  `status` VARCHAR(20) NOT NULL DEFAULT 'indexing',
  `chunk_count` INT NOT NULL DEFAULT 0,
  `error_message` VARCHAR(1000),
  `created_by` BIGINT,
  `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP,
  `update_time` DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY `uk_knowledge_sha` (`sha256`)
) COMMENT 'RAG知识文档';

CREATE TABLE IF NOT EXISTS `knowledge_chunk` (
  `id` BIGINT PRIMARY KEY AUTO_INCREMENT,
  `document_id` BIGINT NOT NULL,
  `chunk_index` INT NOT NULL,
  `title` VARCHAR(300) NOT NULL,
  `keywords` VARCHAR(1000),
  `content` MEDIUMTEXT NOT NULL,
  `embedding` MEDIUMTEXT,
  `embedding_model` VARCHAR(100),
  `embedding_dim` INT,
  `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP,
  KEY `idx_knowledge_doc` (`document_id`)
) COMMENT 'RAG知识分块与向量';
