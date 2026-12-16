CREATE TABLE IF NOT EXISTS `live_sessions` (
  `live_session_id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT,
  `user_id` int(10) UNSIGNED NOT NULL,
  `title` varchar(150) NOT NULL,
  `sport_type` enum('run','ride','walk','hike') NOT NULL,
  `privacy` enum('public','followers','private') NOT NULL,
  `started_at` datetime NOT NULL,
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`live_session_id`),
  UNIQUE KEY `uq_live_sessions_user` (`user_id`),
  KEY `idx_live_sessions_privacy_updated` (`privacy`,`updated_at`),
  CONSTRAINT `fk_live_sessions_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`user_id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `live_session_points` (
  `live_point_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `live_session_id` int(10) UNSIGNED NOT NULL,
  `sequence_no` int(10) UNSIGNED NOT NULL,
  `latitude` decimal(10,7) NOT NULL,
  `longitude` decimal(10,7) NOT NULL,
  `recorded_at` datetime NOT NULL,
  PRIMARY KEY (`live_point_id`),
  UNIQUE KEY `uq_live_points_sequence` (`live_session_id`,`sequence_no`),
  CONSTRAINT `fk_live_points_session` FOREIGN KEY (`live_session_id`) REFERENCES `live_sessions` (`live_session_id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
