--liquibase formatted sql
--changeset u_lab.create_schema runAlways:true runOnChange:true
drop schema if exists u_lab cascade;
create schema u_lab;