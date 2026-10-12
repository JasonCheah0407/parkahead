-- ParkAhead seed data (development only)

-- Parking zones (operating hours 08:00-18:30)
INSERT INTO parking_zones (name, latitude, longitude, rate_per_hour, start_time, end_time) VALUES
('Bandar Sunway - Jalan PJS 11/15',  3.066900, 101.603500, 1.00, '08:00:00', '18:30:00'),
('Sunway Pyramid - Persiaran Kayangan', 3.073300, 101.607000, 2.00, '08:00:00', '18:30:00'),
('SS15 Subang Jaya - Jalan SS 15/4',  3.076000, 101.585800, 1.50, '08:00:00', '18:30:00'),
('SS2 Petaling Jaya - Jalan SS 2/66', 3.119000, 101.624000, 1.50, '08:00:00', '18:30:00'),
('PJ Old Town - Jalan Othman',        3.098000, 101.641000, 1.00, '08:00:00', '18:30:00');

-- Officer account (password: Officer@123)
INSERT INTO users (name, email, password_hash, role) VALUES
('Test Officer', 'officer@parkahead.test',
 '$2b$10$s/zEYF7SPjczW1EZcsGcMu5h6ToatoQNI53cqWL2XoG9swmzrzC.2', 'officer');

-- Test driver account (password: Driver@123)
INSERT INTO users (name, email, password_hash, role) VALUES
('Test Driver', 'driver@parkahead.test',
 '$2b$10$218/culZ3s6Gs3i3J2icpOVRPayzWw5V.kuVYGymZ/D3yZfTY64r.', 'driver');

-- A vehicle for the test driver
INSERT INTO vehicles (user_id, plate_number, vehicle_type)
SELECT id, 'WXY1234', 'Car' FROM users WHERE email = 'driver@parkahead.test';