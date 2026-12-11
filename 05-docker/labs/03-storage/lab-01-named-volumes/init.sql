CREATE TABLE IF NOT EXISTS bootcamp_students (
    id SERIAL PRIMARY KEY,
    student_name VARCHAR(100) NOT NULL,
    module_completed VARCHAR(100) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO bootcamp_students (student_name, module_completed)
VALUES 
    ('Alice', '01-setup-and-basics'),
    ('Bob', '02-images');

