extends RefCounted
class_name CustomerDialogueBank

const QUEUE_MESSAGES: Array[String] = [
	"Antreannya rapi, aroma espressonya bikin sabar menunggu!",
	"Hmm, hari ini enaknya pesan Single Origin atau House Blend ya?",
	"Wangi biji kopi sangrainya sampai ke pintu masuk!",
	"Sabar antre demi segelas kopi racikan tangan barista favorit.",
	"Suasana kedainya nyaman banget, musik dan lampunya pas.",
	"Lihat barista meracik dari dekat seru juga ya!",
	"Kayaknya Cafe Latte hangat bakal cocok banget buat hari ini.",
	"Untung datang sekarang sebelum antreannya makin panjang.",
	"Kopi Susu Gula Aren di sini memang paling juara se-kota.",
	"Desain bar kopinya modern banget, bersih dan rapi!",
	" Sudah nggak sabar nyobain ekstraksi espresso segarnya.",
	"Antre sebentar nggak masalah asal kopinya mantap!",
	" Tadi lewat depan langsung tertarik sama wangi kopinya.",
	"Enaknya nanti duduk di sofa dekat jendela atau lantai dua ya?",
	"Menu Caramel Macchiato-nya kelihatan menggoda sekali.",
	"Senang lihat pelayanan kasir dan bar-nya cekatan.",
	"Biji kopi lokalnya harum banget waktu digiling!",
	"Hari yang padat paling pas dibuka dengan kafein berkualitas.",
	"Teman kantor bilang kopi di kedai ini wajib dicoba.",
	"Sebentar lagi giliranku pesan, siapin QRIS dulu ah!",
]

const ORDERING_MESSAGES: Array[String] = [
	"Halo Kak! Tolong racikkan pesanan kopiku yang paling pas ya.",
	"Permisi Kak, aku pesan satu cup dengan takaran sesuai catatan ya!",
	"Hai Barista! Boleh pesan kopi favoritku hari ini?",
	"Tolong biji kopinya yang segar ya Kak, terima kasih!",
	" Pembayaran via QRIS langsung beres, ditunggu racikannya ya!",
	"Kak, takaran gulanya dibuat pas sesuai pesananku ya.",
	"Satu pesanan spesial buat nemenin kerja hari ini ya Kak!",
	"Halo! Senang bisa mampir lagi, pesan menu andalan seperti biasa ya.",
	"Susunya di-steam lembut ya Kak, biar creamy di mulut!",
	"Aku pesan sekarang ya, nanti kupantau dari meja pick-up.",
	"Layar kasirnya keren banget, pesananku sudah tercatat jelas!",
	"Tolong shot espressonya yang mantap ya Kak Barista!",
	"Boleh dibungkus rapi kalau takeaway ya Kak, makasih banyak!",
	"Pesan satu minuman segar buat balikin fokus hari ini ya.",
	"Halo Kak, semangat bertugas! Aku titip satu pesanan kopi ya.",
	"Wah cepat banget proses kasirnya, lanjut tunggu di pick-up ya!",
	"Pastikan es batunya segar ya Kak, lagi pengin yang dingin-dingin.",
	"Harum banget di depan kasir, jadi makin yakin pilih menu ini!",
	"Terima kasih Kak, kutunggu panggilan namaku di meja pick-up!",
	"Satu racikan terbaik dari tangan barista andalan, silakan Kak!",
]

const PICKUP_MESSAGES: Array[String] = [
	"Asyik, namaku sudah dipanggil! Kopiku kelihatan nikmat banget!",
	"Wah cepat dan rapi sekali penyajiannya, terima kasih Kak Barista!",
	"Kantong coklat takeaway-nya keren dan kokoh, siap dibawa jalan!",
	"Harumnya langsung kecium begitu sampai di meja pick-up!",
	"Terima kasih banyak Kak! Warnanya berlapis cantik banget.",
	"Mantap, sesuai pesanan persis! Aku ambil kopinya sekarang ya.",
	"Gelasnya bersih dan takarannya pas, pelayanan bintang lima!",
	"Akhirnya kopi yang ditunggu siap juga, wangi sekali!",
	"Senang banget dipanggil dengan ramah, makasih ya Kak!",
	"Crema espressonya tebal banget, kelihatan racikan profesional!",
	"Suhu minumannya pas di tangan, langsung siap dinikmati.",
	"Wah kemasannya proper banget, aman dibawa ke kantor!",
	"Terima kasih Barista! Pasti bakal sering langganan ke sini.",
	"Dari tampilannya saja sudah kelihatan segar dan nikmat!",
	"Oke pesanan atas namaku lengkap, makasih pelayanannya Kak!",
	"Aroma susu dan kopinya menyatu sempurna di meja pick-up.",
	"Cepat, ramah, dan presisi. Sukses terus buat kedainya ya!",
	"Sip, kopiku sudah di tangan! Saatnya cari tempat duduk nyaman.",
	"Busa susunya halus banget, nggak sabar langsung seruput!",
	"Makasih Kak Barista, racikanmu selalu bikin hari lebih cerah!",
]

const DINE_IN_REVIEW_MESSAGES: Array[String] = [
	"Review 5/5! Body espressonya tebal dan aftertaste-nya manis alami.",
	"Sumpah ini enak banget, gradasi susu dan kopinya lembut di lidah!",
	"Duduk santai sambil minum kopi sekelas ini benar-benar healing.",
	"Takaran gula dan esnya pas, nggak bikin enek sama sekali!",
	"Aroma Single Origin-nya keluar banget, roasting-nya juara!",
	"Kursinya empuk, suasananya tenang, kopinya bintang lima!",
	"Rasa Caramel dan espressonya seimbang, wajib pesan lagi besok.",
	"Susu Oat-nya gurih dan menyatu mulus sama shot kopi hangatnya.",
	"Gula arennya wangi asli, bukan sekadar manis biasa. Mantap!",
	"Suhu steaming susunya pas 60 derajat, manis alaminya keluar!",
	"Tempat nongkrong paling nyaman buat kerja sambil ngopi sore.",
	"Baru seruput pertama langsung terasa bedanya racikan manual barista!",
	"Balance keasaman dan pahitnya pas banget di langit-langit mulut.",
	"Nggak salah pilih dine-in di sini, gelas keramiknya bikin hangat awet.",
	"Dari lantai mezzanine pemandangannya asyik, kopinya pun nikmat!",
	"Angin di area patio sejuk banget ditemani es kopi segar ini.",
	"Fix jadi coffee shop favorit baru, kualitas rasanya konsisten!",
	"foam susunya silky banget, berasa dibuat dengan sepenuh hati.",
	"Harga segini dengan rasa sekelas specialty coffee benar-benar worth it!",
	"Rasa kopinya clean dan segar, bikin mata langsung melek semangat!",
	"Suka banget sama detail interior kedai ini, bikin betah berjam-jam.",
	"Manisnya sopan, pahit kopinya elegan. Racikan yang sangat matang!",
	"Pelayanan cepat, tempat bersih, rasa kopi juara. Paket lengkap!",
	"Setiap tegukan terasa kaya rasa, barista di sini memang terampil!",
	"Lima bintang tanpa ragu! Nanti mau ajak teman-teman ke sini juga.",
]

const PASSING_GREETINGS: Array[String] = [
	"Hiiii Kak Barista! Semangat ya! 👋",
	"Haiii! Wangi banget racikan kopinya hari ini! 👋",
	"Halo Kak! Senang mampir ke kedai ini! 👋",
	"Hiiii! Ramai terus ya kedainya, mantap! 👋",
	"Permisi Kak Barista, sehat dan sukses selalu ya! 👋",
	"Hai Kak! Suasana kedainya asyik banget lho! 👋",
	"Hiiii! Senyum ramah baristanya bikin betah! 👋",
	"Halo! Nanti aku mau pesan kopi lagi ya! 👋",
	"Haiii Kak! Kedainya bersih dan nyaman sekali! 👋",
	"Hiiii! Semangat meracik kopi terbaiknya ya! 👋",
]

const TIME_PHASE_CHATS := {
	"Subuh": [
		"Udara subuh masih dingin, paling nikmat menghangatkan diri dengan espresso hangat!",
		"Selamat subuh Kak! Kedai buka pagi-pagi begini sangat membantu pejuang pagi.",
		"Suasana subuh tenang sekali, wangi seduhan pertama bikin hati adem.",
	],
	"Pagi Hari": [
		"Selamat pagi Kak Barista! Kopi pagi ini penyelamat sebelum mulai aktivitas!",
		"Cahaya matahari pagi masuk dari kaca depan kelihatan hangat dan segar ya.",
		"Pagi yang cerah! Nggak lengkap rasanya mulai kerja tanpa kopi racikanmu.",
	],
	"Siang Hari": [
		"Selamat siang Kak! Di luar lumayan terik, ngadem di kedai sambil ngopi itu surga!",
		"Jam istirahat siang paling pas mampir ke sini buat isi ulang energi.",
		"Siang-siang begini minuman dingin dengan es batu segar benar-benar juara!",
	],
	"Sore Hari": [
		"Selamat sore Kak! Cahaya senja sore ini cocok banget sama suasana Kopi Senja.",
		"Sore hari pulang kerja memang paling enak duduk santai menikmati kopi hangat.",
		"Langit sore mulai keemasan, nongkrong di patio luar terasa syahdu banget!",
	],
	"Malam Hari": [
		"Selamat malam Kak! Lampu gantung hangat di kedai ini bikin suasana malam romantis.",
		"Malam yang tenang, menyeruput kopi perlahan sambil menikmati angin malam.",
		"Terima kasih masih melayani dengan ramah malam ini ya Kak Barista!",
	],
}


static func get_total_message_count() -> int:
	var count := (
		QUEUE_MESSAGES.size()
		+ ORDERING_MESSAGES.size()
		+ PICKUP_MESSAGES.size()
		+ DINE_IN_REVIEW_MESSAGES.size()
		+ PASSING_GREETINGS.size()
	)
	for k in TIME_PHASE_CHATS:
		count += (TIME_PHASE_CHATS[k] as Array).size()
	return count


static func pick_queue_line(rng: RandomNumberGenerator) -> String:
	return QUEUE_MESSAGES[rng.randi_range(0, QUEUE_MESSAGES.size() - 1)]


static func pick_ordering_line(rng: RandomNumberGenerator, drink_name: String = "") -> String:
	var base := ORDERING_MESSAGES[rng.randi_range(0, ORDERING_MESSAGES.size() - 1)]
	if not drink_name.is_empty() and rng.randf() < 0.55:
		return "Halo Kak! Aku pesan %s ya, tolong dibuat mantap!" % drink_name
	return base


static func pick_pickup_line(rng: RandomNumberGenerator, drink_name: String = "") -> String:
	var base := PICKUP_MESSAGES[rng.randi_range(0, PICKUP_MESSAGES.size() - 1)]
	if not drink_name.is_empty() and rng.randf() < 0.5:
		return "Asyik, %s pesananku sudah siap! Makasih Kak Barista!" % drink_name
	return base


static func pick_dine_in_review(rng: RandomNumberGenerator, drink_name: String = "") -> String:
	var base := DINE_IN_REVIEW_MESSAGES[rng.randi_range(0, DINE_IN_REVIEW_MESSAGES.size() - 1)]
	if not drink_name.is_empty() and rng.randf() < 0.55:
		return "★ 5/5 • %s ini rasanya juara! %s" % [drink_name, base]
	return base


static func pick_passing_greeting(rng: RandomNumberGenerator) -> String:
	return PASSING_GREETINGS[rng.randi_range(0, PASSING_GREETINGS.size() - 1)]


static func build_contextual_chat(
	rng: RandomNumberGenerator,
	time_phase: String,
	customer_state: String,
	drink_name: String,
	customer_name: String
) -> String:
	var phase_list: Array = TIME_PHASE_CHATS.get(time_phase, TIME_PHASE_CHATS["Pagi Hari"])
	var time_line := str(phase_list[rng.randi_range(0, phase_list.size() - 1)])
	if customer_state in ["seated"]:
		return "%s: \"%s %s\"" % [customer_name, time_line, pick_dine_in_review(rng, drink_name)]
	elif customer_state in ["pickup_travel", "pickup_wait"]:
		return "%s: \"%s Aku lagi menuju Meja Pick-Up ambil %s nih!\"" % [
			customer_name,
			time_line,
			drink_name if not drink_name.is_empty() else "kopiku",
		]
	elif customer_state in ["counter", "waiting"]:
		return "%s: \"%s Aku barusan pesan %s, ditunggu racikannya ya!\"" % [
			customer_name,
			time_line,
			drink_name if not drink_name.is_empty() else "kopi spesial",
		]
	elif customer_state in ["queue", "queue_idle"]:
		return "%s: \"%s Rencananya aku mau pesan %s begitu sampai kasir!\"" % [
			customer_name,
			time_line,
			drink_name if not drink_name.is_empty() else "kopi hangat",
		]
	return "%s: \"%s\"" % [customer_name, time_line]


static func get_interactive_dialogues() -> Array[Dictionary]:
	return [
		{
			"id": 1, "context": "ordering",
			"opening": "Halo Kak Barista! Aku lagi bingung pilih kopi yang cocok buat hari ini.",
			"choices": [
				{"player": "Coba Cafe Latte hangat, lembut dan creamy!", "reply": "Wah cocok banget! Susu hangatnya pasti bikin rileks. Aku pesan itu deh!", "closing": "Siap, segera saya racikkan yang terbaik!"},
				{"player": "Kalau mau segar, Kopi Susu Gula Aren juara!", "reply": "Boleh banget tuh! Gula aren di sini katanya paling wangi se-kota.", "closing": "Betul sekali, ditunggu ya di meja pick-up!"},
				{"player": "Mau yang strong? Espresso Single Origin mantap.", "reply": "Mantap! Lagi butuh dorongan kafein biar fokus kerja sampai sore.", "closing": "Siap, ekstraksi segar langsung diproses!"},
			]
		},
		{
			"id": 2, "context": "ordering",
			"opening": "Permisi Kak, biji kopi Single Origin hari ini dari daerah mana ya?",
			"choices": [
				{"player": "Hari ini kita pakai Arabika Gayo, aromanya floral!", "reply": "Asyik! Gayo itu favoritku banget, aftertaste-nya bersih dan manis.", "closing": "Pilihan tepat, langsung saya giling segar!"},
				{"player": "Ada juga House Blend spesial racikan kedai kami.", "reply": "Menarik juga! Keseimbangan cokelat dan karamelnya pasti enak buat latte.", "closing": "Pasti nikmat, silakan tunggu sebentar ya!"},
			]
		},
		{
			"id": 3, "context": "ordering",
			"opening": "Kak, boleh minta takaran gulanya agak dikurangi biar rasa kopinya lebih terasa?",
			"choices": [
				{"player": "Tentu, kita bisa buat tanpa gula atau 1 takaran saja.", "reply": "Pas banget! Cukup 1 takaran saja biar ada sentuhan manis tipis.", "closing": "Siap, saya catat takaran gulanya!"},
				{"player": "Kalau tanpa gula, aroma espressonya bakal makin keluar!", "reply": "Setuju! Memang paling nikmat menikmati karakter asli biji kopinya.", "closing": "Oke, saya racikkan dengan presisi!"},
			]
		},
		{
			"id": 4, "context": "ordering",
			"opening": "Wah antreannya lumayan ramai ya hari ini, pasti kopinya enak banget!",
			"choices": [
				{"player": "Terima kasih sudah sabar menunggu! Kami jaga kualitas tiap gelas.", "reply": "Nggak masalah antre sebentar kalau rasanya memang konsisten enak!", "closing": "Terima kasih atas pengertiannya ya!"},
				{"player": "Hari ini memang sedang banyak pelanggan setia yang mampir.", "reply": "Kelihatan kok dari aroma kopinya yang wangi sampai depan pintu!", "closing": "Semoga pesananmu nanti memuaskan ya!"},
			]
		},
		{
			"id": 5, "context": "ordering",
			"opening": "Kak, di sini ada pilihan susu nabati seperti Oat atau Soy nggak?",
			"choices": [
				{"player": "Ada lengkap! Susu Oat kami paling favorit karena gurih.", "reply": "Wah keren! Aku memang lebih cocok pakai Oat milk, teksturnya silky.", "closing": "Siap, nanti saya steam susu Oat-nya lembut!"},
				{"player": "Susu Soy juga tersedia segar setiap hari.", "reply": "Bagus banget, jarang ada kedai yang stok susu nabatinya selalu segar.", "closing": "Silakan ditunggu racikannya ya!"},
			]
		},
		{
			"id": 6, "context": "ordering",
			"opening": "Kalau pesan takeaway, gelas panasnya aman nggak ya dibawa jalan kaki?",
			"choices": [
				{"player": "Aman! Kita pakai cup panas kokoh plus kantong coklat rapi.", "reply": "Sip banget! Jadi tenang bawa ke kantor tanpa takut tumpah.", "closing": "Pasti aman dan rapi sampai tujuan!"},
				{"player": "Bisa juga dine-in dulu sebentar biar makin santai.", "reply": "Ide bagus juga, tapi hari ini aku buru-buru meeting. Besok deh dine-in!", "closing": "Siap, semangat meeting-nya ya!"},
			]
		},
		{
			"id": 7, "context": "ordering",
			"opening": "Layar kasirnya modern banget ya, transaksi langsung masuk rapi!",
			"choices": [
				{"player": "Iya, sistem POS terbaru supaya pesanan nggak ada yang terlewat.", "reply": "Keren! Pelayanannya jadi terasa cepat dan profesional banget.", "closing": "Terima kasih, kepuasan pelanggan nomor satu!"},
				{"player": "Pembayaran QRIS juga langsung terverifikasi otomatis.", "reply": "Praktis sekali, nggak perlu repot cari uang kembalian lagi.", "closing": "Betul, makin cepat dan nyaman!"},
			]
		},
		{
			"id": 8, "context": "ordering",
			"opening": "Aku baru pertama kali mampir ke kedai ini nih, menu andalannya apa ya?",
			"choices": [
				{"player": "Caramel Macchiato & Kopi Susu Gula Aren paling laris!", "reply": "Wah terdengar menggoda! Aku bakal cobain menu andalan itu hari ini.", "closing": "Selamat mencoba, semoga langsung cocok!"},
				{"player": "Cafe Latte dengan latte art hangat juga jadi favorit di sini.", "reply": "Asyik, nanti aku foto dulu sebelum diminum ya Kak!", "closing": "Boleh banget, saya buatkan yang cantik!"},
			]
		},
		{
			"id": 9, "context": "ordering",
			"opening": "Kak, kalau Double Shot itu jauh lebih kuat rasanya dibanding Single Shot?",
			"choices": [
				{"player": "Iya, body kopinya lebih tebal dan kafeinnya dua kali lipat.", "reply": "Cocok banget nih buat begadang ngerjain deadline nanti malam!", "closing": "Siap, saya ekstraksi dua kali biar mantap!"},
				{"player": "Kalau belum terbiasa kopi kuat, Single Shot sudah sangat pas.", "reply": "Oke deh, aku ikut saran barista saja biar tetap nyaman di lambung.", "closing": "Pilihan bijak, segera saya siapkan!"},
			]
		},
		{
			"id": 10, "context": "ordering",
			"opening": "Es batu di sini pakai es kristal kan Kak? Biar nggak cepat cair.",
			"choices": [
				{"player": "Betul, es kristal higienis supaya rasa kopi tetap pekat.", "reply": "Mantap! Nggak suka banget kalau kopi jadi hambar gara-gara es cepat cair.", "closing": "Dijamin segar sampai tegukan terakhir!"},
				{"player": "Bisa pilih takaran es 1 atau 2 sesuai selera dinginmu.", "reply": "Keren, fleksibel banget! Aku suka yang dinginnya pas.", "closing": "Siap, langsung saya takar sesuai pesanan!"},
			]
		},
		{
			"id": 11, "context": "pagi",
			"opening": "Selamat pagi Kak Barista! Udara pagi ini segar banget ya!",
			"choices": [
				{"player": "Selamat pagi! Paling pas mulai hari dengan kopi hangat.", "reply": "Setuju 100%! Tanpa kopi pagi rasanya semangat belum terkumpul penuh.", "closing": "Semoga harimu lancar dan produktif ya!"},
				{"player": "Pagi! Sudah siap menghadapi aktivitas hari ini?", "reply": "Siap dong, apalagi setelah mencium aroma espresso segar di kedai ini!", "closing": "Semangat terus ya, kopimu segera siap!"},
				{"player": "Cahaya matahari paginya bikin suasana kedai makin hangat.", "reply": "Iya! Duduk dekat jendela kaca pagi-pagi begini rasanya damai banget.", "closing": "Silakan nikmati suasana paginya ya!"},
			]
		},
		{
			"id": 12, "context": "pagi",
			"opening": "Pagi Kak! Kedainya selalu buka tepat waktu ya, salut banget.",
			"choices": [
				{"player": "Kami selalu siap menyambut pelanggan sejak pagi buta.", "reply": "Sangat membantu banget buat pekerja kantor sepertiku sebelum berangkat!", "closing": "Senang bisa jadi bagian rutinitas pagimu!"},
				{"player": "Kepala Toko selalu mengingatkan kami soal kedisiplinan.", "reply": "Pantas saja pelayanan dan kebersihan kedainya selalu terjaga rapi!", "closing": "Terima kasih banyak atas apresiasinya!"},
			]
		},
		{
			"id": 13, "context": "pagi",
			"opening": "Wangi gilingan kopi pertama di pagi hari itu benar-benar nggak ada lawan!",
			"choices": [
				{"player": "Biji kopi baru saja kami buka kemasannya pagi ini.", "reply": "Pantas aromanya kuat dan segar sekali sampai ke area duduk!", "closing": "Nikmati seduhan paling segar pagi ini!"},
				{"player": "Aroma kopi pagi memang terapi terbaik sebelum kerja.", "reply": "Benar banget, langsung bikin mood naik drastis!", "closing": "Semoga hari ini penuh kabar baik ya!"},
			]
		},
		{
			"id": 14, "context": "pagi",
			"opening": "Halo pagi! Hari ini aku ada presentasi penting, doain lancar ya Kak!",
			"choices": [
				{"player": "Pasti lancar! Kopi spesial ini bakal bikin kamu makin fokus.", "reply": "Amin! Makasih doanya Kak Barista, jadi makin percaya diri nih!", "closing": "Sukses besar untuk presentasinya ya!"},
				{"player": "Tarik napas pelan, nikmati kopinya dulu biar tenang.", "reply": "Saran yang bagus, kadang memang butuh jeda sebentar sebelum mulai.", "closing": "Semangat, kamu pasti bisa!"},
			]
		},
		{
			"id": 15, "context": "pagi",
			"opening": "Pagi-pagi duduk di patio luar sambil ngopi kayaknya asyik ya?",
			"choices": [
				{"player": "Asyik banget! Angin paginya masih sejuk di bawah payung patio.", "reply": "Oke, nanti setelah kopiku jadi aku langsung cari kursi di patio!", "closing": "Selamat bersantai di area patio!"},
				{"player": "Di lantai mezzanine atas juga pemandangannya keren lho.", "reply": "Wah boleh juga tuh, bisa lihat suasana kedai dari atas!", "closing": "Silakan pilih spot ternyamanmu!"},
			]
		},
		{
			"id": 16, "context": "pagi",
			"opening": "Selamat pagi! Tadi aku habis lari pagi di taman, langsung mampir sini.",
			"choices": [
				{"player": "Wah sehat sekali! Mau yang dingin menyegarkan atau hangat?", "reply": "Yang dingin pakai es batu kayaknya langsung nyess di tenggorokan!", "closing": "Siap, es kopi segar langsung meluncur!"},
				{"player": "Keren banget rutin olahraga pagi! Istirahat dulu di sini.", "reply": "Makasih Kak! Memang paling enak pendinginan sambil ngopi santai.", "closing": "Selamat beristirahat ya!"},
			]
		},
		{
			"id": 17, "context": "pagi",
			"opening": "Kak, pagi ini musik latar di kedainya enak banget didengar!",
			"choices": [
				{"player": "Kita pilih playlist akustik santai khusus suasana pagi.", "reply": "Bikin hati adem banget, serasa lagi liburan padahal hari kerja!", "closing": "Senang mendengarnya, selamat menikmati!"},
				{"player": "Biar pelanggan makin betah nongkrong atau kerja dari sini.", "reply": "Berhasil banget! Aku jadi pengin sering-sering WFC di sini.", "closing": "Kami selalu terbuka menyambutmu!"},
			]
		},
		{
			"id": 18, "context": "siang",
			"opening": "Siang Kak! Di luar panas terik banget, untung di dalam kedai adem!",
			"choices": [
				{"player": "Selamat datang! Es kopi segar siap balikin energimu siang ini.", "reply": "Nah itu dia yang kucari! Tenggorokan langsung terasa lega deh.", "closing": "Segera saya racikkan yang dingin mantap!"},
				{"player": "Silakan duduk santai dulu biar rasa gerahnya hilang.", "reply": "Makasih banyak Kak, AC-nya sejuk dan kursinya juga nyaman!", "closing": "Nikmati waktu istirahat siangmu ya!"},
			]
		},
		{
			"id": 19, "context": "siang",
			"opening": "Jam istirahat kantor paling enak memang kabur sebentar ke coffee shop ini.",
			"choices": [
				{"player": "Betul! Rehat 30 menit sambil ngopi bikin pikiran segar lagi.", "reply": "Iya, kalau terus-terusan di depan layar kantor bisa pusing sendiri.", "closing": "Selamat istirahat siang ya!"},
				{"player": "Mau pesan cepat supaya nggak telat balik ke kantor?", "reply": "Boleh banget Kak, terima kasih sudah pengertian!", "closing": "Siap, langsung saya proses cepat!"},
			]
		},
		{
			"id": 20, "context": "siang",
			"opening": "Halo siang Kak! Siang-siang begini paling laris minuman apa nih?",
			"choices": [
				{"player": "Es Kopi Susu Gula Aren dan Iced Caramel Macchiato paling dicari!", "reply": "Wajar sih, manis dinginnya pas banget melawan terik matahari siang.", "closing": "Boleh dicoba kalau mau yang segar!"},
				{"player": "Iced Americano juga banyak dipesan biar mata tetap melek.", "reply": "Wah iya, habis makan siang biasanya langsung ngantuk berat!", "closing": "Dijamin langsung melek lagi nanti!"},
			]
		},
		{
			"id": 21, "context": "siang",
			"opening": "Siang Kak! Area taman dan air mancur di depan kelihatan asri banget ya.",
			"choices": [
				{"player": "Iya, kami rawat setiap hari supaya suasananya tetap hijau.", "reply": "Kelihatan banget terawatnya, bikin mata segar pas baru datang.", "closing": "Terima kasih sudah memperhatikan detailnya!"},
				{"player": "Suara air mancurnya juga bikin area patio terasa sejuk.", "reply": "Bener banget, nanti sore aku mau ajak teman nongkrong di sana!", "closing": "Kami tunggu kedatangannya lagi ya!"},
			]
		},
		{
			"id": 22, "context": "siang",
			"opening": "Permisi Kak, di lantai dua mezzanine masih ada kursi kosong nggak ya?",
			"choices": [
				{"player": "Masih ada spot nyaman kok, tinggal naik lewat tangga timur.", "reply": "Asyik! Di atas enak banget buat buka laptop sambil kerja.", "closing": "Silakan langsung naik dan pilih kursinya!"},
				{"player": "Di lantai satu dekat jendela juga banyak sofa empuk.", "reply": "Wah dekat jendela juga oke nih, pencahayaannya bagus!", "closing": "Silakan pilih tempat yang paling nyaman!"},
			]
		},
		{
			"id": 23, "context": "siang",
			"opening": "Kak Barista nggak capek berdiri terus melayani pelanggan siang ini?",
			"choices": [
				{"player": "Justru makin semangat kalau lihat pelanggan puas sama kopinya!", "reply": "Wah dedikasinya luar biasa! Pantas kedai ini selalu ramai.", "closing": "Terima kasih banyak atas dukungannya!"},
				{"player": "Nanti kalau jeda sepi saya juga sempatkan duduk sebentar.", "reply": "Jangan lupa jaga kesehatan dan minum air putih juga ya Kak!", "closing": "Siap, terima kasih perhatiannya!"},
			]
		},
		{
			"id": 24, "context": "sore",
			"opening": "Selamat sore Kak! Cahaya senja sore ini cantik banget masuk ke kedai.",
			"choices": [
				{"player": "Selamat sore! Memang momen paling syahdu di Kopi Senja.", "reply": "Sesuai banget sama nama kedainya! Rasanya tenang melihat langit oranye.", "closing": "Selamat menikmati suasana senja ya!"},
				{"player": "Sore begini paling enak ditemani Cafe Latte hangat.", "reply": "Tepat sekali! Kombinasi senja dan latte hangat nggak pernah salah.", "closing": "Segera saya buatkan yang paling lembut!"},
			]
		},
		{
			"id": 25, "context": "sore",
			"opening": "Sore Kak! Akhirnya kelar juga kerjaan hari ini, saatnya self-reward!",
			"choices": [
				{"player": "Kerja keras hari ini pantas dirayakan dengan kopi terbaik!", "reply": "Makasih Kak! Satu gelas kopi enak sudah cukup bikin lelah hilang.", "closing": "Selamat menikmati waktu santaimu!"},
				{"player": "Hari ini pekerjaannya padat sekali ya?", "reply": "Lumayan banget, tapi begitu masuk kedai ini langsung terasa lega.", "closing": "Silakan bersantai sepuasnya di sini!"},
			]
		},
		{
			"id": 26, "context": "sore",
			"opening": "Halo sore! Angin sore di area patio luar lagi adem banget ya!",
			"choices": [
				{"player": "Betul, jam segini patio jadi spot paling favorit pelanggan.", "reply": "Asyik banget buat ngobrol santai sambil lihat jalanan sore.", "closing": "Silakan nikmati angin sorenya!"},
				{"player": "Lampu-lampu taman juga sebentar lagi mulai menyala hangat.", "reply": "Wah pasti estetik banget pemandangannya nanti!", "closing": "Pasti bikin betah berlama-lama!"},
			]
		},
		{
			"id": 27, "context": "sore",
			"opening": "Sore Kak, teman-temanku sebentar lagi nyusul ke sini buat nongkrong.",
			"choices": [
				{"player": "Wah seru! Meja besar di lounge siap menampung kalian.", "reply": "Mantap! Mereka semua penasaran sama Kopi Susu Gula Aren di sini.", "closing": "Kami siap melayani kalian semua!"},
				{"player": "Mau pesan duluan atau sekalian tunggu teman-teman datang?", "reply": "Aku pesan satu dulu deh buat pemanasan sambil nunggu mereka!", "closing": "Siap, pesanan pertama segera diproses!"},
			]
		},
		{
			"id": 28, "context": "sore",
			"opening": "Kak, aroma kopi pas sore hari gini kok rasanya makin nikmat ya?",
			"choices": [
				{"player": "Mungkin karena suhu udara mulai turun, jadi aroma lebih terasa!", "reply": "Masuk akal juga! Bikin pengin nambah satu gelas lagi nanti.", "closing": "Dengan senang hati kalau mau pesan lagi!"},
				{"player": "Suasana santai sore hari memang bikin indra perasa lebih rileks.", "reply": "Benar banget, serasa nggak ada beban pikiran sama sekali.", "closing": "Selamat menikmati sore yang tenang!"},
			]
		},
		{
			"id": 29, "context": "sore",
			"opening": "Sore Kak Barista! Tadi aku lihat ruangan Coffee Academy di sebelah keren banget!",
			"choices": [
				{"player": "Iya, di sana pelanggan bisa belajar cupping dan mengenal rasa kopi.", "reply": "Kapan-kapan aku mau ikut kelasnya ah, pengin bisa seduh sendiri!", "closing": "Silakan banget, pasti seru pengalamannya!"},
				{"player": "Ada area Self-Service juga buat yang mau eksperimen seduh manual.", "reply": "Konsep kedainya lengkap banget, nggak cuma sekadar tempat ngopi!", "closing": "Terima kasih sudah menyukai konsep kami!"},
			]
		},
		{
			"id": 30, "context": "malam",
			"opening": "Selamat malam Kak! Lampu gantung hangat di kedai ini bikin suasana romantis ya.",
			"choices": [
				{"player": "Selamat malam! Pencahayaan hangat memang sengaja kami atur begini.", "reply": "Nyaman banget di mata, nggak silau dan terasa sangat homey.", "closing": "Selamat menikmati malam yang tenang!"},
				{"player": "Malam-malam masih kuat minum kopi nih?", "reply": "Kuat dong, justru malam hari ide-ide kreatif baru pada muncul!", "closing": "Semoga inspirasinya mengalir deras ya!"},
			]
		},
		{
			"id": 31, "context": "malam",
			"opening": "Malam Kak! Terima kasih ya masih buka dan melayani dengan ramah.",
			"choices": [
				{"player": "Sama-sama! Kami senang menemani pelanggan sampai malam.", "reply": "Susah lho cari coffee shop malam yang kualitas kopinya tetap terjaga.", "closing": "Kualitas selalu jadi prioritas kami!"},
				{"player": "Malam hari biasanya suasananya lebih tenang dan syahdu.", "reply": "Iya, enak banget buat baca buku atau refleksi diri sebelum pulang.", "closing": "Silakan nikmati ketenangan malam ini!"},
			]
		},
		{
			"id": 32, "context": "malam",
			"opening": "Halo malam! Udara malam agak dingin, paling cocok pesan apa ya?",
			"choices": [
				{"player": "Cafe Latte panas 65 derajat bakal menghangatkan badanmu!", "reply": "Sempurna! Susu hangat dengan sedikit aroma espresso itu juara.", "closing": "Segera saya steam susu hangatnya!"},
				{"player": "Caramel Macchiato hangat juga nikmat buat penutup hari.", "reply": "Wah manis karamel hangat di malam hari pasti bikin hati senang!", "closing": "Siap, pesanan hangat segera meluncur!"},
			]
		},
		{
			"id": 33, "context": "malam",
			"opening": "Malam Kak, aku lagi lembur ngerjain proyek nih. Butuh asupan kopi!",
			"choices": [
				{"player": "Semangat lemburnya! Mau saya buatkan Double Shot biar makin melek?", "reply": "Boleh banget! Tapi tetap kasih susu biar rasanya lembut ya.", "closing": "Siap, racikan booster lembur segera jadi!"},
				{"player": "Jangan lupa istirahat juga kalau sudah selesai nanti ya.", "reply": "Siap Kak, makasih banyak sudah diingatkan! Ramah banget sih.", "closing": "Sukses dan lancar proyeknya ya!"},
			]
		},
		{
			"id": 34, "context": "malam",
			"opening": "Pemandangan jalan utama di malam hari dari kaca depan kelihatan keren banget!",
			"choices": [
				{"player": "Lampu kendaraan yang lewat memang jadi pemandangan unik di malam hari.", "reply": "Rasanya seperti di film-film, duduk di dalam kedai hangat sambil lihat kota.", "closing": "Nikmati pemandangannya sambil menyeruput kopi!"},
				{"player": "Kalau duduk di mezzanine atas, sudut pandangnya lebih luas lagi.", "reply": "Boleh banget tuh, nanti aku bawa kopiku ke lantai atas!", "closing": "Hati-hati di tangga ya, selamat bersantai!"},
			]
		},
		{
			"id": 35, "context": "santai",
			"opening": "Kopinya enak banget Kak! Gradasi susu dan espressonya lembut di lidah.",
			"choices": [
				{"player": "Senang sekali mendengarnya! Suhu steaming susunya pas kan?", "reply": "Pas banget! Nggak terlalu panas dan rasa manis alami susunya keluar.", "closing": "Terima kasih atas ulasan positifnya!"},
				{"player": "Boleh kasih tahu kalau ada takaran yang mau disesuaikan nanti.", "reply": "Sudah sempurna banget kok! Fix bakal jadi pelanggan tetap di sini.", "closing": "Kami tunggu kedatanganmu lagi ya!"},
			]
		},
		{
			"id": 36, "context": "santai",
			"opening": "Kursi di area lounge ini empuk banget, bikin betah duduk berjam-jam!",
			"choices": [
				{"player": "Memang kami pilih furnitur yang ergonomis supaya pelanggan nyaman.", "reply": "Terasa banget bedanya, punggung nggak pegal walaupun kerja lama.", "closing": "Silakan betah-betah di sini ya!"},
				{"player": "Kalau mau suasana beda, area outdoor taman juga sejuk lho.", "reply": "Nanti setelah gelas ini habis aku coba jalan-jalan ke taman deh!", "closing": "Selamat menikmati suasana kedai kami!"},
			]
		},
		{
			"id": 37, "context": "santai",
			"opening": "Aku suka banget sama interior kayu dan hijau di kedai ini, estetik!",
			"choices": [
				{"player": "Terima kasih! Kami ingin menghadirkan nuansa alam yang hangat.", "reply": "Berhasil banget! Setiap sudutnya cocok buat foto-foto.", "closing": "Silakan abadikan momenmu di sini!"},
				{"player": "Kebersihan dan kerapian area bar juga selalu kami jaga.", "reply": "Kelihatan banget kok, mesin kopinya mengkilap dan tertata rapi!", "closing": "Apresiasimu sangat berarti bagi kami!"},
			]
		},
		{
			"id": 38, "context": "santai",
			"opening": "Baru seruput pertama langsung terasa bedanya racikan manual barista!",
			"choices": [
				{"player": "Setiap shot espresso selalu kami kalibrasi supaya rasanya stabil.", "reply": "Pantas crema-nya tebal dan nggak ada rasa gosong sama sekali!", "closing": "Selamat menikmati sampai tetes terakhir!"},
				{"player": "Senang kamu bisa merasakan detail karakter biji kopinya!", "reply": "Iya, ada hint cokelat dan kacang yang lembut banget di akhir.", "closing": "Wah lidahmu peka sekali terhadap kopi!"},
			]
		},
		{
			"id": 39, "context": "santai",
			"opening": "Tadi aku lihat kamu meracik di bar cepat dan rapi sekali gerakannya!",
			"choices": [
				{"player": "Sudah terbiasa latihan setiap hari supaya pelanggan nggak menunggu lama.", "reply": "Keren banget, kelihatan profesional seperti barista kelas dunia!", "closing": "Terima kasih banyak pujiannya!"},
				{"player": "Tata letak stasiun bar yang rapi juga sangat membantu kecepatan kerja.", "reply": "Iya, alurnya dari kasir sampai meja pick-up kelihatan mulus sekali!", "closing": "Senang kamu memperhatikannya!"},
			]
		},
		{
			"id": 40, "context": "santai",
			"opening": "Gelas keramiknya bagus ya, panas kopinya jadi awet lebih lama.",
			"choices": [
				{"player": "Betul, untuk dine-in panas kami selalu pakai cangkir keramik tebal.", "reply": "Detail kecil seperti ini yang bikin pengalaman ngopi terasa mewah.", "closing": "Semoga makin nikmat kopinya ya!"},
				{"player": "Untuk minuman dingin dine-in kita pakai gelas kaca bening.", "reply": "Pantas tadi lihat meja sebelah gelas es kopinya kelihatan cantik berlapis!", "closing": "Besok boleh coba varian dinginnya juga!"},
			]
		},
		{
			"id": 41, "context": "santai",
			"opening": "Menurut Kak Barista, paling enak ngopi sambil dengar musik atau baca buku?",
			"choices": [
				{"player": "Baca buku sambil dengar musik akustik pelan itu kombinasi terbaik!", "reply": "Setuju! Rasanya waktu berjalan lebih lambat dan pikiran jadi jernih.", "closing": "Selamat menikmati waktu santaimu!"},
				{"player": "Ngobrol santai bareng teman juga nggak kalah seru lho.", "reply": "Bener juga, minggu depan aku mau ajak keluarga ke sini!", "closing": "Kami tunggu kedatangan keluargamu ya!"},
			]
		},
		{
			"id": 42, "context": "santai",
			"opening": "Pintu kaca otomatis di depan canggih banget ya, langsung kebuka pas mendekat!",
			"choices": [
				{"player": "Iya, supaya pelanggan yang bawa banyak barang atau kopi tetap mudah lewat.", "reply": "Kepikiran banget detail kenyamanannya! Serasa masuk kafe modern di mall.", "closing": "Kenyamanan pelanggan selalu utama!"},
				{"player": "Sekaligus menjaga suhu dingin AC di dalam ruangan tetap stabil.", "reply": "Pantas di dalam sini selalu adem meskipun banyak orang keluar masuk!", "closing": "Betul sekali, biar makin betah!"},
			]
		},
		{
			"id": 43, "context": "pickup",
			"opening": "Asyik, namaku sudah dipanggil! Kopinya harum banget dari jauh!",
			"choices": [
				{"player": "Silakan dinikmati, hati-hati masih hangat ya!", "reply": "Siap Kak! Terima kasih banyak atas racikan dan pelayanannya yang ramah.", "closing": "Sama-sama, selamat menikmati!"},
				{"player": "Sudah sesuai semua ya pesanannya?", "reply": "Persis banget sesuai permintaan! Tampilannya juga super rapi.", "closing": "Senang mendengarnya, selamat ngopi!"},
			]
		},
		{
			"id": 44, "context": "pickup",
			"opening": "Wah cepat banget jadinya! Padahal aku baru saja selesai bayar di kasir.",
			"choices": [
				{"player": "Kami selalu berusaha menyajikan pesanan secepat dan sepresisi mungkin.", "reply": "Pelayanan bintang lima! Pasti aku rekomendasikan ke teman-teman.", "closing": "Terima kasih banyak dukungannya!"},
				{"player": "Kebetulan tadi sedang ada batch racikan yang sama jadi makin efisien!", "reply": "Wah pinter banget manajemen bar-nya! Keren!", "closing": "Selamat menikmati kopinya ya!"},
			]
		},
		{
			"id": 45, "context": "pickup",
			"opening": "Terima kasih Kak! Kantong coklat takeaway-nya kokoh dan estetik banget.",
			"choices": [
				{"player": "Sama-sama! Aman dibawa di motor atau jalan kaki.", "reply": "Mantap, jadi nggak khawatir tumpah di jalan. Sampai jumpa besok!", "closing": "Hati-hati di jalan ya!"},
				{"player": "Kalau mau sedotan atau tisu tambahan ada di samping meja pick-up ya.", "reply": "Oke siap, lengkap banget fasilitasnya. Makasih banyak!", "closing": "Dengan senang hati!"},
			]
		},
		{
			"id": 46, "context": "hujan",
			"opening": "Hujan di luar lumayan deras ya! Untung tadi aku bawa payung.",
			"choices": [
				{"player": "Syukurlah nggak kehujanan! Paling pas menghangatkan diri dengan kopi panas.", "reply": "Bener banget! Nggak ada yang lebih nikmat dari kopi hangat pas hujan.", "closing": "Segera saya buatkan yang hangat nikmat!"},
				{"player": "Silakan berteduh dulu di dalam sampai hujannya reda.", "reply": "Makasih banyak Kak! Suasana hujan dilihat dari balik kaca kedai ini syahdu banget.", "closing": "Selamat berteduh dan bersantai ya!"},
			]
		},
		{
			"id": 47, "context": "hujan",
			"opening": "Suara rintik hujan di luar ditambah wangi kopi di dalam bikin ngantuk santai!",
			"choices": [
				{"player": "Hati-hati ketiduran, kopinya bakal bantu jaga fokus tetap segar!", "reply": "Haha iya juga! Tapi memang suasana hujan di sini nyaman banget.", "closing": "Nikmati momen hujan yang tenang ini!"},
				{"player": "Atap kedai kita kedap hujan jadi di dalam tetap kering dan hangat.", "reply": "Nyaman sekali, berasa punya tempat persembunyian favorit pas hujan!", "closing": "Kami selalu siap menyambutmu kapan saja!"},
			]
		},
		{
			"id": 48, "context": "santai",
			"opening": "Kak, Bu Ratna Kepala Toko kelihatan ramah dan teliti banget ya mengawasi kedai.",
			"choices": [
				{"player": "Betul, beliau selalu kasih misi harian biar pelayanan kami makin oke.", "reply": "Pantas kedai ini terus berkembang dan makin banyak pelanggannya!", "closing": "Terima kasih, kami terus belajar jadi lebih baik!"},
				{"player": "Kami satu tim selalu kompak menjaga kualitas kopi di sini.", "reply": "Kelihatan banget auranya positif! Sukses terus buat tim kedai ini!", "closing": "Amin, terima kasih doanya!"},
			]
		},
		{
			"id": 49, "context": "santai",
			"opening": "Boleh tanya Kak, rahasia bikin kopi susu yang creamy tapi kopinya tetap terasa apa ya?",
			"choices": [
				{"player": "Kuncinya di suhu steaming susu 60°C dan ekstraksi espresso yang seimbang.", "reply": "Wah ilmu baru nih! Pantas rasa kopi di sini nggak kalah sama kafe luar negeri.", "closing": "Senang bisa berbagi tips kopi!"},
				{"player": "Pemilihan biji kopi yang baru disangrai juga sangat menentukan.", "reply": "Keren banget, kelihatan kalau barista di sini benar-benar paham ilmunya!", "closing": "Terima kasih banyak apresiasinya!"},
			]
		},
		{
			"id": 50, "context": "santai",
			"opening": "Terima kasih sudah bikin tempat nongkrong senyaman ini di sudut kota!",
			"choices": [
				{"player": "Terima kasih kembali! Kehadiran pelanggan seperti kamu yang bikin kedai hidup.", "reply": "Pasti bakal sering mampir lagi! Semangat terus ya Kak Barista!", "closing": "Sampai jumpa di kunjungan berikutnya!"},
				{"player": "Semoga setiap gelas kopi di sini selalu membawa energi positif.", "reply": "Selalu berhasil bikin hariku lebih cerah kok! Lima bintang buat kedai ini!", "closing": "Terima kasih banyak, selamat beraktivitas!"},
			]
		},
	]


static func pick_interactive_dialogue(
	rng: RandomNumberGenerator,
	time_phase: String,
	customer_state: String,
	weather_name: String = "Cerah"
) -> Dictionary:
	var all_dialogues := get_interactive_dialogues()
	var preferred_contexts: Array[String] = []
	var w := weather_name.to_lower()
	if w.contains("hujan") or w.contains("gerimis") or w.contains("badai"):
		preferred_contexts.append("hujan")
	if customer_state in ["counter", "waiting", "queue", "queue_idle"]:
		preferred_contexts.append("ordering")
	elif customer_state in ["pickup_travel", "pickup_wait"]:
		preferred_contexts.append("pickup")
	elif customer_state == "seated":
		preferred_contexts.append("santai")

	match time_phase:
		"Subuh", "Pagi Hari":
			preferred_contexts.append("pagi")
		"Siang Hari":
			preferred_contexts.append("siang")
		"Sore Hari":
			preferred_contexts.append("sore")
		"Malam Hari":
			preferred_contexts.append("malam")

	var matches: Array[Dictionary] = []
	for d in all_dialogues:
		if preferred_contexts.has(str(d.get("context", ""))):
			matches.append(d)
	if matches.is_empty():
		matches = all_dialogues
	return matches[rng.randi_range(0, matches.size() - 1)]
