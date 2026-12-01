extension HeadphoneProfile {
    static let catalog: [HeadphoneProfile] = [
        .preset(id: "beyerdynamic-dt770pro-32", name: "DT 770 PRO 32 Ω", brand: "beyerdynamic", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 96, unit: .perMilliwatt, impedance: 32)), // https://europe.beyerdynamic.com/p/dt-770-pro-32-ohm
        .preset(id: "dt770", name: "DT 770 PRO 80 Ω", brand: "beyerdynamic", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 96, unit: .perMilliwatt, impedance: 80)), // https://europe.beyerdynamic.com/p/dt-770-pro
        .preset(id: "beyerdynamic-dt770pro-250", name: "DT 770 PRO 250 Ω", brand: "beyerdynamic", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 96, unit: .perMilliwatt, impedance: 250)), // https://www2.spsc.tugraz.at/add_material/audiotechnik/manuals/40_Kopfhoerer/Beyerdynamic/beyerdynamic_dt770_pro_ba_datenblatt.pdf
        .preset(id: "beyerdynamic-dt770prox", name: "DT 770 PRO X", brand: "beyerdynamic", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 98, unit: .perMilliwatt, impedance: 48)), // https://audiomonkey.ro/cdn/shop/files/DAT_DT770PROX_EN.pdf
        .preset(id: "beyerdynamic-dt880pro-250", name: "DT 880 PRO 250 Ω", brand: "beyerdynamic", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 96, unit: .perMilliwatt, impedance: 250)), // https://europe.beyerdynamic.com/p/dt-880-pro
        .preset(id: "beyerdynamic-dt990pro-80", name: "DT 990 PRO 80 Ω", brand: "beyerdynamic", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 96, unit: .perMilliwatt, impedance: 80)), // https://europe.beyerdynamic.com/p/dt-990-pro
        .preset(id: "beyerdynamic-dt990pro-250", name: "DT 990 PRO 250 Ω", brand: "beyerdynamic", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 96, unit: .perMilliwatt, impedance: 250)), // https://europe.beyerdynamic.com/p/dt-990-pro
        .preset(id: "beyerdynamic-dt900prox", name: "DT 900 PRO X", brand: "beyerdynamic", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 100, unit: .perMilliwatt, impedance: 48)), // https://europe.beyerdynamic.com/p/dt-900-pro-x
        .preset(id: "beyerdynamic-dt1990pro-mk2", name: "DT 1990 PRO MKII", brand: "beyerdynamic", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 94, unit: .perMilliwatt, impedance: 30)), // https://europe.beyerdynamic.com/p/dt-1990-pro
        .preset(id: "sennheiser-hd25", name: "HD 25", brand: "Sennheiser", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 120, unit: .perVolt, impedance: 70)), // https://www.sennheiser.com/globalassets/digizuite/47558-en-hd-25-product-specification-en.pdf
        .preset(id: "sennheiser-hd280pro", name: "HD 280 PRO", brand: "Sennheiser", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 113, unit: .perVolt, impedance: 64)), // https://www.sennheiser.com/globalassets/digizuite/40985-en-hd_280_pro_product_specification_en.pdf
        .preset(id: "sennheiser-hd560s", name: "HD 560S", brand: "Sennheiser", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 110, unit: .perVolt, impedance: 120)), // https://support.sennheiser-hearing.com/hc/en-at/articles/38271134258077-HD-560S-Specifications
        .preset(id: "sennheiser-hd599", name: "HD 599", brand: "Sennheiser", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 106, unit: .perVolt, impedance: 50)), // https://support.sennheiser-hearing.com/hc/en-ie/articles/38273810522141-HD-599-SE-Specifications
        // Sennheiser's "97 dB (1 V)" is widely taken to be a relabelled dB/mW figure: measurements put the HD 600 at
        // 102–103 dB/V, beside the HD 650. Read per mW (102.2 dB/V), the louder reading.
        .preset(id: "sennheiser-hd600", name: "HD 600", brand: "Sennheiser", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 97, unit: .perMilliwatt, impedance: 300)), // https://support.sennheiser-hearing.com/hc/en-gb/articles/38292415494173-HD-600-Specifications
        .preset(id: "sennheiser-hd650", name: "HD 650", brand: "Sennheiser", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 103, unit: .perVolt, impedance: 300)), // https://support.sennheiser-hearing.com/hc/en-at/articles/38295144424989-HD-650-Specifications
        .preset(id: "sennheiser-hd6xx", name: "HD 6XX", brand: "Sennheiser", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 103, unit: .perVolt, impedance: 300)), // https://support.sennheiser-hearing.com/hc/en-us/articles/38298983470749-HD-6XX-Specifications
        .preset(id: "sennheiser-hd660s2", name: "HD 660S2", brand: "Sennheiser", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 104, unit: .perVolt, impedance: 300)), // https://support.sennheiser-hearing.com/hc/en-at/articles/38293792552861-HD-660-S2-Specifications
        .preset(id: "sennheiser-hd800s", name: "HD 800 S", brand: "Sennheiser", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 102, unit: .perVolt, impedance: 300)), // https://support.sennheiser-hearing.com/hc/en-at/articles/38273432554141-HD-800S-Specifications
        .preset(id: "audiotechnica-athm20x", name: "ATH-M20x", brand: "Audio-Technica", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 96, unit: .perMilliwatt, impedance: 47)), // https://www.audio-technica.co.jp/product/ATH-M20x
        .preset(id: "audiotechnica-athm30x", name: "ATH-M30x", brand: "Audio-Technica", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 96, unit: .perMilliwatt, impedance: 47)), // https://www.audio-technica.co.jp/product/ATH-M30x
        .preset(id: "audiotechnica-athm40x", name: "ATH-M40x", brand: "Audio-Technica", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 98, unit: .perMilliwatt, impedance: 35)), // https://www.audio-technica.co.jp/product/ATH-M40x
        .preset(id: "audiotechnica-athm50x", name: "ATH-M50x", brand: "Audio-Technica", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 99, unit: .perMilliwatt, impedance: 38)), // https://www.audio-technica.co.jp/product/ATH-M50x
        .preset(id: "audiotechnica-athm60x", name: "ATH-M60x", brand: "Audio-Technica", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 102, unit: .perMilliwatt, impedance: 38)), // https://www.audio-technica.co.jp/product/ATH-M60x
        .preset(id: "audiotechnica-athm70x", name: "ATH-M70x", brand: "Audio-Technica", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 97, unit: .perMilliwatt, impedance: 35)), // https://www.audio-technica.co.jp/product/ATH-M70x
        .preset(id: "audiotechnica-athr70x", name: "ATH-R70x", brand: "Audio-Technica", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 98, unit: .perMilliwatt, impedance: 470)), // https://www.audio-technica.co.jp/product/ATH-R70x
        .preset(id: "sony-mdr7506", name: "MDR-7506", brand: "Sony", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 106, unit: .perMilliwatt, impedance: 63)), // https://pro.sony/ue_US/pdf/mdr-7506
        .preset(id: "sony-mdrv6", name: "MDR-V6", brand: "Sony", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 106, unit: .perMilliwatt, impedance: 63)), // https://www.abt.com/Sony-Studio-Monitor-Series-Black-Headphones-MDRV6/p/42834.html
        .preset(id: "sony-mdrmv1", name: "MDR-MV1", brand: "Sony", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 100, unit: .perMilliwatt, impedance: 24)), // https://www.sony.jp/headphone/products/MDR-MV1/spec.html
        .preset(id: "sony-mdrcd900st", name: "MDR-CD900ST", brand: "Sony", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 106, unit: .perMilliwatt, impedance: 63)), // https://www.sony.jp/headphone/products/MDR-CD900ST/
        .preset(id: "akg-k240mk2", name: "K240 MKII", brand: "AKG", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 104, unit: .perVolt, impedance: 55)), // https://support.harmanaudio.com/us/en/K240MKII.html
        .preset(id: "akg-k361", name: "K361", brand: "AKG", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 114, unit: .perVolt, impedance: 32)), // https://support.harmanaudio.com/gb/en/headphones/headphones-over-ear/K361-.html
        .preset(id: "akg-k371", name: "K371", brand: "AKG", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 114, unit: .perVolt, impedance: 32)), // https://support.harmanaudio.com/gb/en/headphones/headphones-over-ear/K371-.html
        .preset(id: "akg-k702", name: "K702", brand: "AKG", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 105, unit: .perVolt, impedance: 62)), // https://archive.org/download/manualsonline-id-1fb6d0cc-7bdd-5d64-09de-c8017a24e114/1fb6d0cc-7bdd-5d64-09de-c8017a24e114.pdf
        .preset(id: "akg-k712pro", name: "K712 PRO", brand: "AKG", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 105, unit: .perVolt, impedance: 62)), // https://cn.juno.co.uk/downloads/manual/492017-01U.pdf/
        .preset(id: "akg-k92", name: "K92", brand: "AKG", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 113, unit: .perVolt, impedance: 32)), // https://support.harmanaudio.com/product-registration/K92.html
        .preset(id: "philips-shp9600", name: "SHP9600", brand: "Philips", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 102, unit: .perMilliwatt, impedance: 32)), // https://www.documents.philips.com/assets/20251208/87094e21041f4fedbbb6b3ad00c348c9.pdf
        .preset(id: "hifiman-sundara", name: "Sundara", brand: "HiFiMAN", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 92, unit: .perMilliwatt, impedance: 32)), // https://hifiman.com/attachments/file/20250219/20250219085041_77667.pdf
        .preset(id: "hifiman-he400se", name: "HE400se", brand: "HiFiMAN", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 91, unit: .perMilliwatt, impedance: 32)), // https://hifiman.com/products/detail/310
        .preset(id: "hifiman-editionxs", name: "Edition XS", brand: "HiFiMAN", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 92, unit: .perMilliwatt, impedance: 18)), // https://m.hifiman.com/products/detail/315
        .preset(id: "shure-srh440a", name: "SRH440A", brand: "Shure", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 97, unit: .perMilliwatt, impedance: 40)), // https://www.farnell.com/datasheets/3117989.pdf
        .preset(id: "shure-srh840a", name: "SRH840A", brand: "Shure", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 97, unit: .perMilliwatt, impedance: 40)), // https://cdn.shopify.com/s/files/1/0460/9785/8718/files/SRH840A_Specsheet_A4.pdf
        .preset(id: "koss-portapro", name: "Porta Pro", brand: "Koss", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 101, unit: .perMilliwatt, impedance: 60)), // https://www.bhphotovideo.com/c/product/574785-REG/Koss_PORTAPRO_PortaPro_Stereo_Headphones.html
        .preset(id: "koss-ksc75", name: "KSC75", brand: "Koss", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 101, unit: .perMilliwatt, impedance: 60)), // https://www.adorama.com/koss-ksc75-high-fidelity-ear-clip-headphones/p/ks184838
        .preset(id: "grado-sr60x", name: "SR60x", brand: "Grado", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 99.8, unit: .perMilliwatt, impedance: 38)), // https://ftp.gradolabs.com/headphones/prestige-series/item/127-sr60x
        .preset(id: "grado-sr80x", name: "SR80x", brand: "Grado", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 99.8, unit: .perMilliwatt, impedance: 38)), // https://ftp.gradolabs.com/headphones/prestige-series/item/128-sr80x
        .preset(id: "grado-sr325x", name: "SR325x", brand: "Grado", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 99.8, unit: .perMilliwatt, impedance: 38)), // https://ftp.gradolabs.com/headphones/prestige-series/item/131-sr325x
        .preset(id: "samson-sr850", name: "SR850", brand: "Samson", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 98, unit: .perMilliwatt, impedance: 32)), // https://markertek.com/product/sam-sr850/samson-sr850-studio-reference-headphones
        .preset(id: "superlux-hd681", name: "HD681", brand: "Superlux", category: .overEar, symbol: "headphones",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 98, unit: .perMilliwatt, impedance: 32)), // https://img.static-thomann.de/pics/atg/atgdata/document/specs/218865_c_218865_240434_240433_datasheet_en_online.pdf

        .preset(id: "moondrop-chu2", name: "Chu II", brand: "Moondrop", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 119, unit: .perVolt, impedance: 18)), // https://moondroplab.com/en/products/chu-ii
        .preset(id: "moondrop-aria", name: "Aria", brand: "Moondrop", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 122, unit: .perVolt, impedance: 32)), // https://moondroplab.com/en/products/aria
        .preset(id: "moondrop-blessing3", name: "Blessing 3", brand: "Moondrop", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 120, unit: .perVolt, impedance: 14.8)), // https://headphones.com/products/moondrop-blessing-3-in-ear-headphones
        .preset(id: "truthear-zero", name: "Zero", brand: "Truthear", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 117.5, unit: .perVolt, impedance: 10)), // https://truthear.com/products/zero
        .preset(id: "7hz-salnoteszero", name: "Salnotes Zero", brand: "7Hz", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 108, unit: .perVolt, impedance: 32)), // https://www.audiophonics.fr/en/in-ear-earphones/7hz-salnotes-zero-p-18615.html
        .preset(id: "etymotic-er2xr", name: "ER2XR / ER2SE", brand: "Etymotic", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 116, unit: .perVolt, impedance: 15)), // https://www.etymotic.com/product/er2xr-earphones/
        .preset(id: "etymotic-er4xr", name: "ER4XR / ER4SR", brand: "Etymotic", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 118, unit: .perVolt, impedance: 45)), // https://www.guitarcenter.com/Etymotic-Research/ER4XR-Extended-Response-Earphones.gc
        .preset(id: "shure-se215", name: "SE215", brand: "Shure", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 107, unit: .perMilliwatt, impedance: 17)), // https://www.fullcompass.com/common/files/39162-SE215UserGuide.pdf
        .preset(id: "shure-se535", name: "SE535", brand: "Shure", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 119, unit: .perMilliwatt, impedance: 36)), // https://www.fullcompass.com/common/files/13186-ShureSE535.pdf
        .preset(id: "sennheiser-ie100pro", name: "IE 100 PRO", brand: "Sennheiser", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 115, unit: .perVolt, impedance: 20)), // https://docs.cloud.sennheiser.com/en-us/ie-pro/specifications-ie-100.html
        .preset(id: "sennheiser-ie200", name: "IE 200", brand: "Sennheiser", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 119, unit: .perVolt, impedance: 18)), // https://support.sennheiser-hearing.com/hc/en-at/articles/38270988931101-IE-200-Specifications
        .preset(id: "sennheiser-ie600", name: "IE 600", brand: "Sennheiser", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 118, unit: .perVolt, impedance: 18)), // https://support.sennheiser-hearing.com/hc/en-at/articles/38274335020957-IE-600-Specifications
        .preset(id: "sennheiser-ie900", name: "IE 900", brand: "Sennheiser", category: .inEar, symbol: "earbuds",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 123, unit: .perVolt, impedance: 16)), // https://support.sennheiser-hearing.com/hc/en-at/articles/38276613379101-IE-900-Specifications
        .preset(id: "apple-earpods", name: "EarPods", brand: "Apple", category: .inEar, symbol: "earpods",
                spec: HeadphoneSpec(connection: .macJack, sensitivity: 118, unit: .perVolt, impedance: 42)), // https://reference-audio-analyzer.pro/en/report-pro-hp-generic.php?id=859

        .preset(id: "airpods-1", name: "AirPods (1st generation)", brand: "Apple", category: .airpods, symbol: "airpods",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2002], releaseOrder: 1), // com.apple.airpods
        .preset(id: "airpods-2", name: "AirPods (2nd generation)", brand: "Apple", category: .airpods, symbol: "airpods",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x200F], releaseOrder: 2), // com.apple.airpods-gen2
        .preset(id: "airpods-pro-1", name: "AirPods Pro (1st generation)", brand: "Apple", category: .airpods, symbol: "airpods.pro",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x200E], releaseOrder: 3), // com.apple.airpods-pro
        .preset(id: "airpods-max", name: "AirPods Max", brand: "Apple", category: .airpods, symbol: "airpods.max",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x200A, 0x201F], releaseOrder: 4), // com.apple.airpods-max, com.apple.airpods-max-2024
        .preset(id: "airpods-3", name: "AirPods (3rd generation)", brand: "Apple", category: .airpods, symbol: "airpods.gen3",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2013], releaseOrder: 5), // com.apple.airpods-gen3
        .preset(id: "airPodsPro2", name: "AirPods Pro 2", brand: "Apple", category: .airpods, symbol: "airpods.pro",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2014, 0x2024], namePatterns: ["AirPods Pro 2"], releaseOrder: 6), // com.apple.airpods-pro-gen2, com.apple.airpods-pro-gen2-2023
        // macOS names all five product IDs "AirPods 4" and does not tell the models with and without ANC apart.
        .preset(id: "airpods-4", name: "AirPods 4", brand: "Apple", category: .airpods, symbol: "airpods.gen4",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2019, 0x201B, 0x201C, 0x201E, 0x2020], namePatterns: ["AirPods 4"], releaseOrder: 7), // com.apple.airpods-gen4
        // "airpods.pro.gen3" needs macOS 27.
        .preset(id: "airpods-pro-3", name: "AirPods Pro 3", brand: "Apple", category: .airpods, symbol: "airpods.pro",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2027], namePatterns: ["AirPods Pro"], releaseOrder: 8), // com.apple.airpods-pro-2025
        .preset(id: "airpods-max-2", name: "AirPods Max 2", brand: "Apple", category: .airpods, symbol: "airpods.max",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x202D], namePatterns: ["AirPods Max"], releaseOrder: 9), // com.apple.airpods-max-2
        .preset(id: "airpods-5", name: "AirPods 5", brand: "Apple", category: .airpods, symbol: "airpods.gen4",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2030, 0x2036], namePatterns: ["AirPods"], releaseOrder: 10), // com.apple.airpods-gen5

        .preset(id: "beats-solo3", name: "Beats Solo3 Wireless", brand: "Beats", category: .beats, symbol: "beats.headphones",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2006], namePatterns: ["Solo3"], releaseOrder: 1), // com.apple.beats-headphones
        .preset(id: "powerbeats3", name: "Powerbeats3 Wireless", brand: "Beats", category: .beats, symbol: "beats.powerbeats3",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2003], namePatterns: ["Powerbeats3"], releaseOrder: 2), // com.apple.power-beats-3
        .preset(id: "beatsx", name: "BeatsX", brand: "Beats", category: .beats, symbol: "beats.earphones",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2005], namePatterns: ["BeatsX"], releaseOrder: 3), // com.apple.beats-x
        .preset(id: "beats-studio3", name: "Beats Studio3 Wireless", brand: "Beats", category: .beats, symbol: "beats.headphones",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2009], namePatterns: ["Studio3"], releaseOrder: 4), // com.apple.beats-headphones
        .preset(id: "powerbeats-pro", name: "Powerbeats Pro", brand: "Beats", category: .beats, symbol: "beats.powerbeats.pro",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x200B], releaseOrder: 5), // com.apple.power-beats-pro
        .preset(id: "beats-solo-pro", name: "Beats Solo Pro", brand: "Beats", category: .beats, symbol: "beats.headphones",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x200C], namePatterns: ["Solo Pro"], releaseOrder: 6), // com.apple.beats-headphones
        .preset(id: "powerbeats", name: "Powerbeats", brand: "Beats", category: .beats, symbol: "beats.powerbeats",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x200D], namePatterns: ["Powerbeats"], releaseOrder: 7), // com.apple.power-beats-4
        .preset(id: "beats-flex", name: "Beats Flex", brand: "Beats", category: .beats, symbol: "beats.earphones",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2010], namePatterns: ["Beats Flex"], releaseOrder: 8), // com.apple.beats-flex
        .preset(id: "beats-studio-buds", name: "Beats Studio Buds", brand: "Beats", category: .beats, symbol: "beats.studiobuds",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2011], namePatterns: ["Studio Buds"], releaseOrder: 9), // com.apple.beats-studio-buds
        .preset(id: "beats-fit-pro", name: "Beats Fit Pro", brand: "Beats", category: .beats, symbol: "beats.fitpro",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2012], namePatterns: ["Beats Fit Pro"], releaseOrder: 10), // com.apple.beats-fit-pro
        .preset(id: "beats-studio-buds-plus", name: "Beats Studio Buds +", brand: "Beats", category: .beats, symbol: "beats.studiobuds.plus",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2016], namePatterns: ["Studio Buds +", "Studio Buds+"], releaseOrder: 11), // com.apple.beats-studio-buds-plus
        .preset(id: "beats-studio-pro", name: "Beats Studio Pro", brand: "Beats", category: .beats, symbol: "beats.headphones",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2017], namePatterns: ["Beats Studio Pro"], releaseOrder: 12), // com.apple.beats-studio-pro
        .preset(id: "beats-solo-4", name: "Beats Solo 4", brand: "Beats", category: .beats, symbol: "beats.headphones",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2025], namePatterns: ["Beats Solo 4"], releaseOrder: 13), // com.apple.beats-solo-4
        .preset(id: "beats-solo-buds", name: "Beats Solo Buds", brand: "Beats", category: .beats, symbol: "beats.solobuds",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2026], namePatterns: ["Beats Solo Buds"], releaseOrder: 14), // com.apple.beats-solo-buds
        .preset(id: "powerbeats-pro-2", name: "Powerbeats Pro 2", brand: "Beats", category: .beats, symbol: "beats.powerbeats.pro.2",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x201D], namePatterns: ["Powerbeats Pro"], releaseOrder: 15), // com.apple.power-beats-pro-gen2
        .preset(id: "powerbeats-fit", name: "Powerbeats Fit", brand: "Beats", category: .beats, symbol: "beats.fitpro",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x202F], namePatterns: ["Powerbeats Fit"], releaseOrder: 16), // com.apple.beats-fit-pro-2025
        .preset(id: "beats-360", name: "Beats 360", brand: "Beats", category: .beats, symbol: "beats.headphones",
                spec: HeadphoneSpec(connection: .wireless), productIDs: [0x2038], namePatterns: ["Beats 360"], releaseOrder: 17), // com.apple.beats-360

        .preset(id: "generic", name: "Generic Headphones", brand: nil, category: .generic, symbol: "headphones",
                spec: HeadphoneSpec(connection: .wireless)),
    ]

    /// Caps an unknown headphone output until the user says what it is.
    static let generic: HeadphoneProfile = {
        guard let generic = catalog.first(where: { $0.id == "generic" }) else { preconditionFailure("No generic preset") }
        return generic
    }()

    /// Apple Bluetooth product IDs of speakers, which are not limited automatically.
    static let speakerProductIDs = [0x201A] // com.apple.beats-pill
}
