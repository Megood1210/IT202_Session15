create database session15;
use session15;

create table users (
    user_id int auto_increment primary key,
    username varchar(50) unique,
    email varchar(100) unique,
    password varchar(100),
    created_at datetime default current_timestamp
);

create table user_log (
    log_id int auto_increment primary key,
    user_id int,
    action varchar(50),
    log_time datetime default current_timestamp
);

create table posts (
    post_id int auto_increment primary key,
    user_id int,
    content text,
    like_count int default 0,
    created_at datetime default current_timestamp,
    foreign key (user_id) references users(user_id)
);

create table post_log (
    log_id int auto_increment primary key,
    post_id int,
    action varchar(50),
    log_time datetime default current_timestamp
);

create table likes (
    user_id int,
    post_id int,
    created_at datetime default current_timestamp,
    primary key (user_id, post_id),
    foreign key (user_id) references users(user_id),
    foreign key (post_id) references posts(post_id)
);

create table friends (
    user_id int,
    friend_id int,
    status varchar(20),
    created_at datetime default current_timestamp,
    primary key (user_id, friend_id),
    foreign key (user_id) references users(user_id),
    foreign key (friend_id) references users(user_id)
);

create table comments (
    comment_id int auto_increment primary key,
    post_id int,
    user_id int,
    content text,
    created_at datetime default current_timestamp,
    foreign key (post_id) references posts(post_id),
    foreign key (user_id) references users(user_id)
);
--  Đăng Ký Thành Viên
delimiter //
create procedure sp_register_user(
    in p_username varchar(50),
    in p_password varchar(100),
    in p_email varchar(100)
)
begin
    if exists (select 1 from users where username = p_username) then
        signal sqlstate '45000'
        set message_text = 'username already exists';
    end if;

    if exists (select 1 from users where email = p_email) then
        signal sqlstate '45000'
        set message_text = 'email already exists';
    end if;

    insert into users(username, password, email)
    values (p_username, p_password, p_email);
end//
delimiter ;

create trigger trg_user_register
after insert on users
for each row
insert into user_log(user_id, action) values (new.user_id, 'register');

call sp_register_user('vinh', '123', 'vinh@gmail.com');
call sp_register_user('nam', '123', 'nam@gmail.com');
call sp_register_user('hoa', '123', 'hoa@gmail.com');

select * from users;
select * from user_log;
-- lỗi trùng username
call sp_register_user('vinh', '123', 'x@gmail.com');
--  Đăng Bài Viết
delimiter //
create procedure sp_create_post(
    in p_user_id int,
    in p_content text
)
begin
    if p_content is null or trim(p_content) = '' then
        signal sqlstate '45000'
        set message_text = 'content cannot be empty';
    end if;

    insert into posts(user_id, content)
    values (p_user_id, p_content);
end//
delimiter ;

create trigger trg_create_post
after insert on posts
for each row
insert into post_log(post_id, action) values (new.post_id, 'create_post');

call sp_create_post(1, 'hello world');
call sp_create_post(1, 'my second post');

select * from posts;
select * from post_log;
-- lỗi content rỗng
call sp_create_post(1, '');
-- Thích Bài Viết
create trigger trg_like_post
after insert on likes
for each row
update posts
set like_count = like_count + 1
where post_id = new.post_id;

create trigger trg_unlike_post
after delete on likes
for each row
update posts
set like_count = like_count - 1
where post_id = old.post_id;

insert into likes values (1, 1, now());
insert into likes values (2, 1, now());

select post_id, like_count from posts;

delete from likes where user_id = 2 and post_id = 1;
-- Gửi Lời Mời Kết Bạn
delimiter //
create procedure sp_send_friend_request(
    in p_sender int,
    in p_receiver int
)
begin
    if p_sender = p_receiver then
        signal sqlstate '45000'
        set message_text = 'cannot friend yourself';
    end if;

    if exists (
        select 1 from friends
        where user_id = p_sender and friend_id = p_receiver
    ) then
        signal sqlstate '45000'
        set message_text = 'request already exists';
    end if;

    insert into friends(user_id, friend_id, status)
    values (p_sender, p_receiver, 'pending');
end//
delimiter ;

call sp_send_friend_request(1, 2);
select * from friends;
-- Chấp Nhận Lời Mời Kết Bạn
delimiter //
create procedure sp_accept_friend(
    in p_user int,
    in p_friend int
)
begin
    start transaction;

    -- cập nhật lời mời
    update friends
    set status = 'accepted'
    where user_id = p_user
      and friend_id = p_friend
      and status = 'pending';

    if row_count() = 0 then
        rollback;
        signal sqlstate '45000'
        set message_text = 'no pending request';
    end if;

    -- tạo quan hệ ngược
    insert ignore into friends(user_id, friend_id, status)
    values (p_friend, p_user, 'accepted');

    commit;
end//
delimiter ;

call sp_accept_friend(1, 2);
select * from friends;
-- Quản Lý Mối Quan Hệ Bạn Bè
delimiter //
create procedure sp_remove_friend(
    in p_u1 int,
    in p_u2 int
)
begin
    start transaction;

    delete from friends where user_id = p_u1 and friend_id = p_u2;
    delete from friends where user_id = p_u2 and friend_id = p_u1;

    commit;
end//
delimiter ;

call sp_remove_friend(1, 2);

select * from friends;
-- tạo lại dữ liệu
insert into friends(user_id, friend_id, status) values (1, 2, 'accepted');
insert into friends(user_id, friend_id, status) values (2, 1, 'accepted');

start transaction;
delete from friends where user_id = 1 and friend_id = 2;
rollback;

select * from friends;
-- Quản Lý Xóa Bài Viết
delimiter //
create procedure sp_delete_post(
    in p_post int,
    in p_user int
)
begin
    start transaction;

    if not exists (
        select 1 from posts where post_id = p_post and user_id = p_user
    ) then
        rollback;
        signal sqlstate '45000'
        set message_text = 'not owner';
    end if;

    delete from likes where post_id = p_post;
    delete from comments where post_id = p_post;
    delete from posts where post_id = p_post;

    commit;
end//
delimiter ;
-- tạo bài viết
call sp_create_post(1, 'post for delete demo');
-- thêm like
insert into likes values (2, 3, now());
-- thêm comment
insert into comments(post_id, user_id, content) values (3, 2, 'nice post');

select * from posts;
select * from likes;
select * from comments;

call sp_delete_post(3, 2);
-- Quản Lý Xóa Tài Khoản Người Dùng      
delimiter //
create procedure sp_delete_user(
    in p_user int
)
begin
    start transaction;

    delete from likes where user_id = p_user;
    delete from comments where user_id = p_user;
    delete from posts where user_id = p_user;
    delete from friends where user_id = p_user or friend_id = p_user;
    delete from users where user_id = p_user;

    commit;
end//
delimiter ;

call sp_register_user('user3', '123', 'user3@gmail.com');
call sp_create_post(3, 'user 3 post');

insert into likes values (3, 1, now());

insert into comments(post_id, user_id, content) values (1, 3, 'comment from user 3');

insert into friends(user_id, friend_id, status) values (3, 1, 'accepted');
insert into friends(user_id, friend_id, status) values (1, 3, 'accepted');

select * from users where user_id = 3;
select * from posts where user_id = 3;
select * from likes where user_id = 3;
select * from comments where user_id = 3;
select * from friends where user_id = 3 or friend_id = 3;
			
call sp_delete_user(3);