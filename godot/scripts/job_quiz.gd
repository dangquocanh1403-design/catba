class_name JobQuiz
## Câu hỏi thi học nghề: [câu hỏi, đáp án đúng, hai đáp án sai]. Mỗi nghề 10 câu, lúc thi tự xáo thứ tự câu và đáp án.
## Kiến thức phổ thông, viết đơn giản cho trò chơi, KHÔNG thay cho tài liệu học nghề thật.

const PASS := 8 # đúng từ 8/10 câu là đậu

const SETS := {
	"sua_dien": ["Thợ sửa điện", [
		["Việc đầu tiên trước khi sửa đường dây là gì?", "Cắt điện rồi kiểm tra chắc chắn đã hết điện", "Trèo lên cột ngay cho nhanh", "Tưới nước cho dây nguội"],
		["Khi làm việc với điện phải đeo loại găng nào?", "Găng cách điện", "Găng len", "Tay trần cho dễ làm"],
		["Vật nào dẫn điện tốt?", "Dây đồng", "Thanh gỗ khô", "Ống nhựa"],
		["Thấy người bị điện giật, làm gì trước?", "Ngắt nguồn điện", "Nắm tay kéo họ ra", "Dội nước lên người họ"],
		["Dây điện đứt rơi xuống đường thì phải làm gì?", "Tránh xa, cảnh báo mọi người và báo điện lực", "Nhặt dây cất vào lề", "Lái xe cán qua cho bẹp"],
		["Điện dùng trong nhà ở Việt Nam có điện áp khoảng bao nhiêu?", "220 V", "12 V", "5.000 V"],
		["Trời đang mưa giông, sấm sét thì có nên sửa điện trên cột không?", "Không, đợi tạnh và an toàn đã", "Có, mưa làm mát dây", "Có, nếu làm thật nhanh"],
		["Cầu dao, aptomat dùng để làm gì?", "Đóng, cắt điện và ngắt khi có sự cố", "Làm đèn sáng hơn", "Đo nhiệt độ"],
		["Sào dùng để thao tác với dây điện phải làm bằng gì?", "Vật liệu cách điện", "Sắt", "Nhôm"],
		["Sửa xong, trước khi đóng điện lại cần làm gì?", "Kiểm tra mối nối và báo mọi người tránh ra", "Đóng điện luôn", "Tháo găng rồi sờ thử dây"],
	]],
	"xe_om": ["Lái xe ôm", [
		["Chở khách bằng xe máy, ai phải đội mũ bảo hiểm?", "Cả người lái và khách", "Chỉ người lái", "Chỉ khách"],
		["Gặp đèn đỏ thì làm gì?", "Dừng trước vạch dừng", "Bóp còi rồi chạy qua", "Tăng ga cho kịp"],
		["Một xe ôm thông thường chở mấy khách người lớn?", "Một khách", "Ba khách", "Bao nhiêu cũng được"],
		["Đã uống rượu bia thì có được lái xe không?", "Không", "Được, nếu chạy chậm", "Được, nếu đường vắng"],
		["Muốn rẽ thì phải làm gì trước?", "Bật xi nhan, quan sát rồi mới rẽ", "Rẽ thật nhanh", "Tắt đèn xe"],
		["Khi lái xe mà điện thoại reo thì nên làm gì?", "Tấp vào lề, dừng xe rồi nghe", "Vừa lái vừa cầm máy", "Nhắn tin trả lời"],
		["Qua vạch dành cho người đi bộ có người đang sang đường?", "Giảm tốc độ, nhường đường", "Bóp còi đuổi họ", "Lách qua trước mặt họ"],
		["Trời mưa đường trơn thì lái thế nào?", "Chạy chậm, giữ khoảng cách, phanh nhẹ", "Chạy nhanh cho đỡ ướt", "Phanh gấp liên tục"],
		["Ở đường hai chiều, xe phải đi bên nào?", "Bên phải", "Bên trái", "Giữa đường"],
		["Khách muốn xuống xe thì dừng ở đâu?", "Sát lề phải, chỗ an toàn", "Giữa ngã tư", "Giữa lòng đường"],
	]],
	"taxi": ["Lái taxi", [
		["Trước khi xe chạy, tài xế và khách cần làm gì?", "Thắt dây an toàn", "Mở hết cửa xe", "Bật nhạc thật to"],
		["Khách lên xe, tính tiền thế nào cho đúng?", "Đúng giá cước đã báo", "Đòi thêm giữa đường", "Không báo giá cho khách"],
		["Khách để quên đồ trên xe thì làm gì?", "Liên hệ trả lại khách", "Giữ làm của mình", "Vứt đi"],
		["Trước khi mở cửa xe phải làm gì?", "Nhìn gương, nhìn phía sau", "Mở thật mạnh", "Bóp còi rồi mở"],
		["Xe cứu thương hú còi phía sau thì làm gì?", "Giảm tốc độ, tránh sang phải nhường đường", "Chạy đua với xe đó", "Dừng giữa đường"],
		["Buồn ngủ khi đang lái thì nên làm gì?", "Dừng chỗ an toàn để nghỉ", "Chạy nhanh cho tỉnh", "Nhắm mắt một lát"],
		["Khoảng cách với xe phía trước khi chạy nhanh nên thế nào?", "Xa hơn lúc chạy chậm", "Càng sát càng tốt", "Không cần để ý"],
		["Khách giục vượt đèn đỏ thì làm gì?", "Từ chối, giải thích để giữ an toàn", "Vượt luôn", "Vượt nếu khách trả thêm"],
		["Ban đêm gặp xe ngược chiều thì dùng đèn gì?", "Đèn chiếu gần", "Đèn chiếu xa", "Tắt hết đèn"],
		["Xe chạy bằng pin sắp hết điện thì nên làm gì?", "Tới trạm sạc trước khi nhận khách tiếp", "Cứ chạy tới khi dừng", "Đổ xăng vào xe"],
	]],
	"xe_dien": ["Lái xe điện du lịch", [
		["Xe điện du lịch chạy bằng gì?", "Pin, ắc quy", "Xăng", "Dầu"],
		["Trước khi xe lăn bánh cần kiểm tra gì?", "Khách đã ngồi yên, bám chắc", "Khách đã chụp ảnh xong chưa", "Không cần kiểm tra"],
		["Xe điện không có cửa kín nên phải nhắc khách điều gì?", "Không thò tay, chân ra ngoài", "Đứng lên cho mát", "Nhảy xuống khi xe chạy"],
		["Có nhiều khách hơn số ghế thì làm gì?", "Chở đủ số ghế, số còn lại đi chuyến sau", "Cho khách đứng bám ngoài xe", "Cho khách ngồi lên nóc"],
		["Xuống dốc thì lái thế nào?", "Đi chậm, rà phanh", "Thả trôi thật nhanh", "Tắt máy cho đỡ tốn điện"],
		["Qua khu đông người đi bộ thì làm gì?", "Chạy chậm, sẵn sàng dừng", "Bóp còi liên tục và chạy nhanh", "Nhắm mắt đi qua"],
		["Dừng đón khách ở đâu là đúng?", "Điểm dừng hoặc sát lề an toàn", "Giữa vòng xoay", "Trên vạch người đi bộ"],
		["Khi đỗ xe cần làm gì?", "Kéo phanh tay, rút chìa khóa", "Để xe trôi tự do", "Để nguyên chìa khóa cho tiện"],
		["Sạc pin xe điện nên làm ở đâu?", "Trạm sạc khô ráo, đúng loại", "Ngoài trời mưa", "Cạnh bếp lửa"],
		["Khách du lịch hỏi đường thì nên thế nào?", "Chỉ dẫn lịch sự, đúng chỗ", "Mặc kệ khách", "Chỉ bừa cho xong"],
	]],
}


## Đề thi: mảng {ask, picks: [chữ], right: chỉ số đúng}.
static func make(id: String) -> Array:
	var out := []
	var list: Array = (SETS[id][1] as Array).duplicate()
	list.shuffle()
	for q: Array in list:
		var picks: Array = q.slice(1)
		picks.shuffle()
		out.append({"ask": q[0], "picks": picks, "right": picks.find(q[1])})
	return out
