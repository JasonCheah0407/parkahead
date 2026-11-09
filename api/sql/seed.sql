-- ParkAhead seed data (development only)

-- Parking zones (operating hours 08:00-18:30)
INSERT INTO parking_zones (name, latitude, longitude, rate_per_hour, start_time, end_time) VALUES
('Bandar Sunway - Jalan PJS 11/15',  3.066900, 101.603500, 1.00, '08:00:00', '18:30:00'),
('Sunway Pyramid - Persiaran Kayangan', 3.073300, 101.607000, 2.00, '08:00:00', '18:30:00'),
('SS15 Subang Jaya - Jalan SS 15/4',  3.076000, 101.585800, 1.50, '08:00:00', '18:30:00'),
('SS2 Petaling Jaya - Jalan SS 2/66', 3.119000, 101.624000, 1.50, '08:00:00', '18:30:00'),
('PJ Old Town - Jalan Othman',        3.098000, 101.641000, 1.00, '08:00:00', '18:30:00');

-- More Klang Valley zones (approximate coordinates, development only)
INSERT INTO parking_zones (name, latitude, longitude, rate_per_hour, start_time, end_time) VALUES
('Monash University Malaysia - Jalan Lagoon Selatan', 3.064100, 101.600700, 1.00, '08:00:00', '18:30:00'),
('Sunway Geo Avenue - Jalan Lagoon Selatan', 3.060700, 101.603200, 1.50, '08:00:00', '18:30:00'),
('Taylor''s University Lakeside - Jalan Taylors', 3.062300, 101.615800, 1.00, '08:00:00', '18:30:00'),
('Subang Parade - Jalan SS 16/1', 3.083800, 101.587400, 2.00, '08:00:00', '18:30:00'),
('Empire Subang - Jalan SS 16/1', 3.080900, 101.580200, 2.00, '08:00:00', '18:30:00'),
('USJ Taipan - Jalan USJ 10/1', 3.048500, 101.587800, 1.00, '08:00:00', '18:30:00'),
('Paradigm Mall - Jalan SS 7/26A', 3.107600, 101.593700, 2.00, '08:00:00', '18:30:00'),
('1 Utama - Lebuh Bandar Utama', 3.150000, 101.615000, 2.50, '08:00:00', '18:30:00'),
('TTDI - Jalan Datuk Sulaiman', 3.139600, 101.630000, 1.50, '08:00:00', '18:30:00'),
('Damansara Uptown - Jalan SS 21/37', 3.134300, 101.622400, 1.50, '08:00:00', '18:30:00'),
('Mid Valley - Lingkaran Syed Putra', 3.117700, 101.677000, 3.00, '08:00:00', '18:30:00'),
('Bangsar Village - Jalan Telawi', 3.129600, 101.669800, 2.50, '08:00:00', '18:30:00'),
('Pavilion KL - Jalan Raja Chulan', 3.148800, 101.713400, 3.00, '08:00:00', '18:30:00'),
('KLCC - Jalan Ampang', 3.157900, 101.711600, 3.00, '08:00:00', '18:30:00');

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