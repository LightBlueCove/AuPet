-- 萌宠智伴：为「一年级1班」补充同学（学生账号 20250101 张小明所属班级）
-- 目标：学生端「班级首页」多显示几位同学及其宠物卡片。
-- 说明：可重复执行，已存在的学号不会被重复插入。

USE teacher_psych_system;

-- ---------- 1. 新增同学 ----------
INSERT INTO students
  (name, student_no, password, class_id, gender, avatar, email, points,
   task_completion_rate, mood_index, mood_status, personality, grade_level)
SELECT '梁小乐', '20250121', MD5('123456'), c.id, 'male', '/images/avatars/dz.jpg',
       'liangxiaole@school.com', 990, 99, 5, '良好', '活泼开朗，喜欢和小伙伴一起完成任务', 'lower_primary'
FROM classes c WHERE c.name = '一年级1班'
  AND NOT EXISTS (SELECT 1 FROM students WHERE student_no = '20250121');

INSERT INTO students
  (name, student_no, password, class_id, gender, avatar, email, points,
   task_completion_rate, mood_index, mood_status, personality, grade_level)
SELECT '方小雨', '20250122', MD5('123456'), c.id, 'female', '/images/avatars/hx.jpg',
       'fangxiaoyu@school.com', 905, 90, 5, '良好', '安静细心，喜欢画画和阅读', 'lower_primary'
FROM classes c WHERE c.name = '一年级1班'
  AND NOT EXISTS (SELECT 1 FROM students WHERE student_no = '20250122');

INSERT INTO students
  (name, student_no, password, class_id, gender, avatar, email, points,
   task_completion_rate, mood_index, mood_status, personality, grade_level)
SELECT '唐小媛', '20250123', MD5('123456'), c.id, 'female', '/images/avatars/zw.jpg',
       'tangxiaoyuan@school.com', 870, 87, 5, '良好', '乐于助人，是班里的热心小帮手', 'lower_primary'
FROM classes c WHERE c.name = '一年级1班'
  AND NOT EXISTS (SELECT 1 FROM students WHERE student_no = '20250123');

INSERT INTO students
  (name, student_no, password, class_id, gender, avatar, email, points,
   task_completion_rate, mood_index, mood_status, personality, grade_level)
SELECT '石小龙', '20250124', MD5('123456'), c.id, 'male', '/images/avatars/jsj.jpg',
       'shixiaolong@school.com', 805, 80, 5, '良好', '精力充沛，喜欢运动和动手实验', 'lower_primary'
FROM classes c WHERE c.name = '一年级1班'
  AND NOT EXISTS (SELECT 1 FROM students WHERE student_no = '20250124');

INSERT INTO students
  (name, student_no, password, class_id, gender, avatar, email, points,
   task_completion_rate, mood_index, mood_status, personality, grade_level)
SELECT '谢小然', '20250125', MD5('123456'), c.id, 'female', '/images/avatars/kg.jpg',
       'xiexiaoran@school.com', 735, 74, 5, '良好', '好奇心强，爱提问也爱观察', 'lower_primary'
FROM classes c WHERE c.name = '一年级1班'
  AND NOT EXISTS (SELECT 1 FROM students WHERE student_no = '20250125');

INSERT INTO students
  (name, student_no, password, class_id, gender, avatar, email, points,
   task_completion_rate, mood_index, mood_status, personality, grade_level)
SELECT '段小希', '20250126', MD5('123456'), c.id, 'female', '/images/avatars/stu.jpg',
       'duanxiaoxi@school.com', 690, 69, 5, '良好', '做事有耐心，喜欢照顾小动物', 'lower_primary'
FROM classes c WHERE c.name = '一年级1班'
  AND NOT EXISTS (SELECT 1 FROM students WHERE student_no = '20250126');

INSERT INTO students
  (name, student_no, password, class_id, gender, avatar, email, points,
   task_completion_rate, mood_index, mood_status, personality, grade_level)
SELECT '崔小舟', '20250127', MD5('123456'), c.id, 'male', '/images/avatars/dz.jpg',
       'cuixiaozhou@school.com', 645, 65, 5, '良好', '喜欢讲故事，愿意和同学分享', 'lower_primary'
FROM classes c WHERE c.name = '一年级1班'
  AND NOT EXISTS (SELECT 1 FROM students WHERE student_no = '20250127');

INSERT INTO students
  (name, student_no, password, class_id, gender, avatar, email, points,
   task_completion_rate, mood_index, mood_status, personality, grade_level)
SELECT '常小满', '20250128', MD5('123456'), c.id, 'male', '/images/avatars/kg.jpg',
       'changxiaoman@school.com', 580, 58, 5, '良好', '性格温和，正在慢慢养成学习习惯', 'lower_primary'
FROM classes c WHERE c.name = '一年级1班'
  AND NOT EXISTS (SELECT 1 FROM students WHERE student_no = '20250128');

-- ---------- 2. 为新增同学绑定宠物（班级首页卡片上的宠物） ----------
INSERT INTO student_pets (student_id, pet_id, pet_name, pet_exp, pet_level, is_active)
SELECT s.id, 3, '小熊豆豆', 920, 'A', 1 FROM students s
WHERE s.student_no = '20250121'
  AND NOT EXISTS (SELECT 1 FROM student_pets sp WHERE sp.student_id = s.id AND sp.is_active = 1);

INSERT INTO student_pets (student_id, pet_id, pet_name, pet_exp, pet_level, is_active)
SELECT s.id, 4, '企鹅奇奇', 880, 'B', 1 FROM students s
WHERE s.student_no = '20250122'
  AND NOT EXISTS (SELECT 1 FROM student_pets sp WHERE sp.student_id = s.id AND sp.is_active = 1);

INSERT INTO student_pets (student_id, pet_id, pet_name, pet_exp, pet_level, is_active)
SELECT s.id, 5, '小兔糖糖', 1010, 'S', 1 FROM students s
WHERE s.student_no = '20250123'
  AND NOT EXISTS (SELECT 1 FROM student_pets sp WHERE sp.student_id = s.id AND sp.is_active = 1);

INSERT INTO student_pets (student_id, pet_id, pet_name, pet_exp, pet_level, is_active)
SELECT s.id, 6, '小鸟啾啾', 830, 'A', 1 FROM students s
WHERE s.student_no = '20250124'
  AND NOT EXISTS (SELECT 1 FROM student_pets sp WHERE sp.student_id = s.id AND sp.is_active = 1);

INSERT INTO student_pets (student_id, pet_id, pet_name, pet_exp, pet_level, is_active)
SELECT s.id, 7, '刺猬点点', 760, 'B', 1 FROM students s
WHERE s.student_no = '20250125'
  AND NOT EXISTS (SELECT 1 FROM student_pets sp WHERE sp.student_id = s.id AND sp.is_active = 1);

INSERT INTO student_pets (student_id, pet_id, pet_name, pet_exp, pet_level, is_active)
SELECT s.id, 8, '松鼠果果', 700, 'B', 1 FROM students s
WHERE s.student_no = '20250126'
  AND NOT EXISTS (SELECT 1 FROM student_pets sp WHERE sp.student_id = s.id AND sp.is_active = 1);

INSERT INTO student_pets (student_id, pet_id, pet_name, pet_exp, pet_level, is_active)
SELECT s.id, 9, '狗狗皮皮', 660, 'C', 1 FROM students s
WHERE s.student_no = '20250127'
  AND NOT EXISTS (SELECT 1 FROM student_pets sp WHERE sp.student_id = s.id AND sp.is_active = 1);

INSERT INTO student_pets (student_id, pet_id, pet_name, pet_exp, pet_level, is_active)
SELECT s.id, 10, '考拉安安', 610, 'C', 1 FROM students s
WHERE s.student_no = '20250128'
  AND NOT EXISTS (SELECT 1 FROM student_pets sp WHERE sp.student_id = s.id AND sp.is_active = 1);

-- ---------- 3. 同步班级人数 ----------
UPDATE classes c
SET c.student_count = (SELECT COUNT(*) FROM students s WHERE s.class_id = c.id)
WHERE c.name = '一年级1班';
