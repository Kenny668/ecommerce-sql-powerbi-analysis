-- 创建规模化测试数据库
CREATE DATABASE IF NOT EXISTS ecommerce_scale_test;

USE ecommerce_scale_test;

-- 重建测试表，保证每次实验从干净环境开始
DROP TABLE IF EXISTS order_items_scale;
DROP TABLE IF EXISTS orders_scale;

CREATE TABLE orders_scale (
    order_id INT NOT NULL,
    order_date DATE,
    order_status VARCHAR(20),
    PRIMARY KEY (order_id)
);

CREATE TABLE order_items_scale (
    item_id INT NOT NULL,
    
	-- 暂不为 order_id 创建索引，用于后续索引优化实验
    order_id INT,
    
    quantity INT,
    unit_price DECIMAL(10,2),
    discount_rate DECIMAL(5,2),
    PRIMARY KEY (item_id)
);