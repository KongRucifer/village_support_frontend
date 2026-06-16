ສິ່ງທີ່ຈະເກີດຂຶ້ນ
ໜ້າ Dashboard → ກົດ ⚙️ → ເຫັນ menu ນີ້:

┌─────────────────────────┐
│  ພາສາ                   │
│  🇱🇦 ລາວ          ✓    │
│  🇬🇧 ອັງກິດ             │
│  ─────────────────────  │
│  ຮູບລັກສະນາ             │
│  ☀️ ສະຫວ່າງ             │
│  🌙 ມືດ                 │
│  🔆 ລະບົບ         ✓    │
│  ─────────────────────  │
│  🌐 Server URL          │  ← ໃໝ່
└─────────────────────────┘
ກົດ "Server URL" → Dialog popup:

┌─────────────────────────────────────┐
│  🌐 Server URL                      │
│                                     │
│  ┌─────────────────────────────┐    │
│  │ http://192.168.43.x:5000/.. │    │  ← type IP laptop ຢູ່ນີ້
│  └─────────────────────────────┘    │
│                                     │
│  💡 ຕົວຢ່າງ: http://192.168.43.5:5000/api/v1  │
│                                     │
│  [Reset ຄ່າເລີ່ມຕົ້ນ]  [ຍົກເລີກ] [ບັນທຶກ] │
└─────────────────────────────────────┘
ຂັ້ນຕອນໃຊ້ງານຈິງ (ໃນຊີວິດຈິງ):
ເປີດ Hotspot ໃນມືຖື
laptop ຕໍ່ WiFi hotspot
ເບິ່ງ IP laptop ດ້ວຍ ipconfig → ໄດ້ 192.168.43.5 (ຕົວຢ່າງ)
ເປີດ app → ⚙️ → Server URL
Type: http://192.168.43.5:5000/api/v1
ກົດ ບັນທຶກ → app ໃຊ້ URL ນີ້ທັນທີ
login → ຊີ້ໄປ backend ທີ່ laptop ທັນທີ ✅
ກົດ Reset:
ກັບໄປໃຊ້ URL production http://183.182.104.202:8083/api/v1 ອັດຕະໂນມັດ
ດັ່ງນັ້ນ ແມ່ນ — field ນັ້ນໃສ່ IP ຂອງ laptop (backend) ທີ່ run NestJS ຢູ່, ບໍ່ຕ້ອງ build APK ໃໝ່ທຸກຄັ້ງ.

ຢາກໃຫ້ຂ້ອຍ code ເລີຍ ບໍ່?

## ⚠️ Firewall (ຖ້າຕໍ່ບໍ່ໄດ້)
Run ໃນ PowerShell Administrator 1 ຄັ້ງ:

netsh advfirewall firewall add rule name="VillageBackend5000" dir=in action=allow protocol=TCP localport=5000
