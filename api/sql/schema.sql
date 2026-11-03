CREATE TABLE users (
  id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  email VARCHAR(150) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('driver','officer') NOT NULL DEFAULT 'driver',
  fcm_token VARCHAR(255) NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE vehicles (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  plate_number VARCHAR(20) NOT NULL UNIQUE,
  vehicle_type VARCHAR(30) NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE parking_zones (
  id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  latitude DECIMAL(9,6) NOT NULL,
  longitude DECIMAL(9,6) NOT NULL,
  rate_per_hour DECIMAL(6,2) NOT NULL,
  start_time TIME NOT NULL DEFAULT '08:00:00',
  end_time TIME NOT NULL DEFAULT '18:30:00'
) ENGINE=InnoDB;

CREATE TABLE parking_sessions (
  id INT AUTO_INCREMENT PRIMARY KEY,
  vehicle_id INT NOT NULL,
  zone_id INT NOT NULL,
  activation_at DATETIME NOT NULL,
  start_time DATETIME NULL,
  end_time DATETIME NULL,
  duration_minutes INT NOT NULL,
  status ENUM('SCHEDULED','ACTIVE','EXPIRED','CANCELLED') NOT NULL DEFAULT 'SCHEDULED',
  amount DECIMAL(8,2) NOT NULL,
  expiry_warned TINYINT(1) NOT NULL DEFAULT 0,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (vehicle_id) REFERENCES vehicles(id) ON DELETE CASCADE,
  FOREIGN KEY (zone_id) REFERENCES parking_zones(id),
  INDEX idx_status_activation (status, activation_at)
) ENGINE=InnoDB;

CREATE TABLE payments (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  type ENUM('SESSION','SUMMONS') NOT NULL,
  reference_id INT NOT NULL,
  amount DECIMAL(8,2) NOT NULL,
  status ENUM('SUCCESS','FAILED') NOT NULL,
  paid_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE summons (
  id INT AUTO_INCREMENT PRIMARY KEY,
  vehicle_id INT NOT NULL,
  session_id INT NULL,
  officer_id INT NOT NULL,
  zone_id INT NOT NULL,
  offence VARCHAR(150) NOT NULL,
  fine_amount DECIMAL(8,2) NOT NULL,
  status ENUM('UNPAID','PAID') NOT NULL DEFAULT 'UNPAID',
  issued_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  paid_at DATETIME NULL,
  FOREIGN KEY (vehicle_id) REFERENCES vehicles(id),
  FOREIGN KEY (session_id) REFERENCES parking_sessions(id),
  FOREIGN KEY (officer_id) REFERENCES users(id),
  FOREIGN KEY (zone_id) REFERENCES parking_zones(id)
) ENGINE=InnoDB;

CREATE TABLE notifications (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  title VARCHAR(150) NOT NULL,
  body VARCHAR(500) NOT NULL,
  type VARCHAR(30) NOT NULL,
  is_read TINYINT(1) NOT NULL DEFAULT 0,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE weather_alerts (
  id INT AUTO_INCREMENT PRIMARY KEY,
  zone_id INT NOT NULL,
  condition_code INT NOT NULL,
  sent_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (zone_id) REFERENCES parking_zones(id)
) ENGINE=InnoDB;

CREATE TABLE summons (
  id INT AUTO_INCREMENT PRIMARY KEY,
  vehicle_id INT NULL,
  plate_number VARCHAR(20) NOT NULL,
  session_id INT NULL,
  officer_id INT NOT NULL,
  zone_id INT NOT NULL,
  offence VARCHAR(150) NOT NULL,
  fine_amount DECIMAL(8,2) NOT NULL,
  status ENUM('UNPAID','PAID') NOT NULL DEFAULT 'UNPAID',
  issued_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  paid_at DATETIME NULL,
  FOREIGN KEY (vehicle_id) REFERENCES vehicles(id),
  FOREIGN KEY (session_id) REFERENCES parking_sessions(id),
  FOREIGN KEY (officer_id) REFERENCES users(id),
  FOREIGN KEY (zone_id) REFERENCES parking_zones(id),
  INDEX idx_summons_plate (plate_number)
) ENGINE=InnoDB;