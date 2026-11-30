-- 在 mysql 命令行执行，不要在 Workbench 里跑。
-- Workbench 默认 30 秒会断开，而且不允许 LOAD DATA LOCAL INFILE。
-- 服务器只允许读取 D:/MySQL/MySQL Server 8.0/Uploads 里的文件。

CREATE DATABASE IF NOT EXISTS retailrocket DEFAULT CHARACTER SET utf8mb4;
USE retailrocket;

SET SESSION foreign_key_checks = 0;
SET SESSION unique_checks = 0;
SET SESSION net_read_timeout = 3600;
SET SESSION net_write_timeout = 3600;

DROP TABLE IF EXISTS events;
DROP TABLE IF EXISTS item_properties;
DROP TABLE IF EXISTS category_tree;

-- CSV 列顺序：timestamp, visitorid, event, itemid, transactionid
-- 不要加自增 id，否则五列会错位，view 会被写进整数列。
CREATE TABLE events (
  timestamp      BIGINT NOT NULL,
  visitorid      INT NOT NULL,
  event          VARCHAR(20) NOT NULL,
  itemid         INT NOT NULL,
  transactionid  VARCHAR(30) NULL
);

LOAD DATA INFILE 'D:/MySQL/MySQL Server 8.0/Uploads/events.csv'
INTO TABLE events
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(timestamp, visitorid, event, itemid, @transactionid)
SET transactionid = NULLIF(@transactionid, '');

-- 父类目为空的有 25 行。导入时先不加外键，避免父行还没写入就被拒绝。
CREATE TABLE category_tree (
  categoryid INT NOT NULL,
  parentid   INT NULL,
  PRIMARY KEY (categoryid)
);

LOAD DATA INFILE 'D:/MySQL/MySQL Server 8.0/Uploads/category_tree.csv'
INTO TABLE category_tree
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(categoryid, @parentid)
SET parentid = NULLIF(@parentid, '');

-- value 最长 455 个字符，VARCHAR(255) 会在严格模式下报错。
CREATE TABLE item_properties (
  timestamp BIGINT NOT NULL,
  itemid    INT NOT NULL,
  property  VARCHAR(255) NOT NULL,
  value     VARCHAR(512) NULL
);

LOAD DATA INFILE 'D:/MySQL/MySQL Server 8.0/Uploads/item_properties_part1.csv'
INTO TABLE item_properties
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA INFILE 'D:/MySQL/MySQL Server 8.0/Uploads/item_properties_part2.csv'
INTO TABLE item_properties
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

ALTER TABLE events
  ADD INDEX idx_visitor_time (visitorid, timestamp);

ALTER TABLE item_properties
  ADD INDEX idx_itemid (itemid);

ALTER TABLE category_tree
  ADD CONSTRAINT fk_category_parent
  FOREIGN KEY (parentid) REFERENCES category_tree (categoryid);

SET SESSION foreign_key_checks = 1;
SET SESSION unique_checks = 1;

SELECT 'events' AS table_name, COUNT(*) AS rows_n FROM events
UNION ALL
SELECT 'category_tree', COUNT(*) FROM category_tree
UNION ALL
SELECT 'item_properties', COUNT(*) FROM item_properties;
