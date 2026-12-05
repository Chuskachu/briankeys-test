// v0.48i (Corrector Lab Phase 3): the data the context
// machinery runs on, stored exactly like WordLists.swift —
// ONE text block per table, parsed when the keyboard first
// needs it (200k string literals once choked the compiler
// for 4,5 hours; text blocks never have).
//
// 1. THE BIGRAM SEED: the top 5.000 pairs of the lab's
//    Spanish bigram table (OPUS OpenSubtitles v2018, the
//    table of LABLOG entry #12), folded forms, lines
//    "word1 word2 count". Entry #13 measured this slice
//    decision-for-decision identical to the full
//    1.164.328-pair table on the whole Phase 2 bench —
//    the floor lands at count 539, and (o, por) = 494 sits
//    BELOW it on purpose: opor is carried by the
//    function-word prior, as measured, not by the seed.
//    The keyboard's own learned bigram counts add on top
//    (KeyboardViewController.bigramPairCount).
//    v0.55i adds the ENGLISH seed beside it: the top
//    5.000 pairs of the lab's English table (same OPUS
//    source and method, LABLOG entry #22; floor count
//    694, 66,8 KB), so the context counts are bilingual.
//    A pair attested in both seeds takes the MAX count
//    (see seedCount).
// 2. PATTERN 1's twin pairs (LABLOG entry #12): every
//    -ar preterite/subjunctive fold-twin pair (…é / …e)
//    the lab's infinitive-anchored test admits over the
//    shipped word lists — 945 pairs, shipped as DATA
//    ("preterite subjunctive" per line), never as
//    morphology rules.
// 3. THE PATTERN LISTS: pattern 1's 71 triggers + 3 past
//    markers, pattern 2's 55 hand-reviewed feminine
//    adjectives + 39 determiners (patterns_v1.py is the
//    spec; entry #13 measured the whole footprint at
//    ~1,13 KB).
import Foundation

enum BigramData {

    // MARK: - Bigram seed

    /// The pair's seed count across BOTH language tables
    /// (v0.55i). The two seeds' vocabularies are
    /// effectively disjoint (only 9 of 5.000 pairs appear
    /// in both), and a pair attested in both takes the
    /// MAX of the two counts — the stronger attestation,
    /// never the sum (summing would double-count a
    /// genuinely shared pair; the lab's gates consult
    /// one language's table at a time, and MAX is the
    /// single-dictionary equivalent of that consultation).
    static func seedCount(_ a: String, _ b: String) -> Int {
        let k = a + "\u{1}" + b
        return max(seed[k] ?? 0, seedEN[k] ?? 0)
    }

    private static let seed: [String: Int] = {
        var m: [String: Int] = [:]
        for line in seedRaw.split(separator: "\n") {
            let p = line.split(separator: " ")
            if p.count == 3, let c = Int(p[2]) {
                m[String(p[0]) + "\u{1}" + String(p[1])] = c
            }
        }
        return m
    }()

    private static let seedEN: [String: Int] = {
        var m: [String: Int] = [:]
        for line in seedENRaw.split(separator: "\n") {
            let p = line.split(separator: " ")
            if p.count == 3, let c = Int(p[2]) {
                m[String(p[0]) + "\u{1}" + String(p[1])] = c
            }
        }
        return m
    }()

    private static let seedRaw = """
a alguien 7864
a algun 797
a ayudar 710
a bailar 980
a bordo 1847
a buscar 2993
a buscarlo 549
a cabo 709
a cada 833
a cambiar 726
a cambio 910
a cargo 920
a casa 12730
a casar 827
a cenar 1821
a comer 1660
a comprar 825
a creer 780
a cualquier 844
a cualquiera 582
a dar 3047
a decir 2994
a dejar 1851
a dios 2443
a donde 3872
a dormir 1766
a dos 1102
a echar 590
a el 4034
a ella 2688
a ellos 1121
a empezar 926
a encontrar 933
a entrar 1146
a esa 3279
a ese 5308
a eso 2145
a esos 1682
a esta 3111
a estar 3153
a estas 728
a este 4653
a esto 1368
a estos 1100
a hablar 2408
a hacer 10394
a hacerlo 1688
a ir 3818
a jugar 1357
a km 766
a la 71881
a las 16260
a llamar 1377
a llegar 853
a llevar 1098
a lo 3973
a los 26506
a mama 946
a mano 680
a matar 2519
a menos 2420
a menudo 1303
a metros 585
a mi 36741
a mis 3105
a morir 2012
a nada 637
a nadie 6058
a necesitar 721
a ningun 1169
a ninguna 1056
a no 848
a nosotros 1822
a nuestra 1382
a nuestro 1852
a nuestros 1012
a nueva 827
a otra 1322
a otro 2042
a otros 922
a pagar 862
a papa 795
a parar 560
a paris 648
a partir 1371
a pasar 2024
a pensar 1101
a perder 1182
a pesar 1560
a poner 1150
a por 2004
a proposito 1282
a punto 2177
a que 11177
a quedar 749
a quien 7046
a quienes 546
a regresar 621
a saber 830
a sacar 655
a salir 2703
a salvo 2073
a seguir 656
a ser 6513
a si 1075
a solas 869
a su 17066
a sus 4650
a tener 3057
a ti 9825
a tiempo 1836
a tocar 542
a toda 1167
a todas 1232
a todo 2201
a todos 8091
a tomar 2329
a trabajar 2663
a traves 3374
a tu 11897
a tus 1904
a ud 1037
a un 21379
a una 9864
a uno 2037
a unos 905
a usar 607
a usted 2206
a ustedes 643
a veces 6601
a venir 1167
a ver 11867
a verla 656
a verlo 853
a verme 955
a verte 1115
a vivir 1100
a volar 634
a volver 1320
abre la 1667
abrir la 661
acaba de 2733
acabamos de 784
acaban de 690
acabar con 725
acabas de 1041
acabo de 3326
acabo el 685
acerca de 3722
acuerdas de 1011
acuerdo con 908
acuerdo de 694
ademas de 810
adonde va 599
adonde vamos 768
adonde vas 2123
agente mulder 581
agua de 594
ah no 759
ah si 3377
ahi abajo 617
ahi dentro 890
ahi es 691
ahi esta 3057
ahi fuera 760
ahi viene 590
ahi y 795
ahora a 546
ahora el 852
ahora en 935
ahora es 2028
ahora esta 1034
ahora estoy 747
ahora la 823
ahora lo 1069
ahora me 1576
ahora mismo 4786
ahora no 3228
ahora que 3836
ahora se 1157
ahora si 1332
ahora solo 594
ahora te 826
ahora tengo 640
ahora ya 715
al auto 579
al bano 1012
al capitan 646
al carajo 1087
al chico 775
al cine 752
al dia 1361
al diablo 1302
al doctor 572
al dr 799
al fin 1098
al final 2737
al frente 785
al hombre 1070
al hospital 1187
al hotel 584
al infierno 907
al lado 1580
al mando 713
al menos 4769
al mismo 961
al mundo 1293
al norte 598
al otro 1961
al parecer 583
al principio 1382
al pueblo 619
al que 2259
al respecto 1177
al senor 697
al sr 2026
al suelo 860
al sur 632
al telefono 607
al tipo 762
al trabajo 759
alegra que 1014
alegro de 2005
alejate de 802
algo a 682
algo asi 3808
algo bueno 557
algo como 686
algo con 722
algo de 5594
algo en 1961
algo esta 556
algo malo 820
algo mas 3690
algo muy 985
algo para 2431
algo por 1060
algo que 9037
algo sobre 1000
alguien a 711
alguien como 635
alguien con 658
alguien de 706
alguien en 1000
alguien lo 544
alguien mas 1414
alguien me 1249
alguien que 3784
alguien se 907
alguien tiene 746
algun dia 2250
algun lugar 1021
algun problema 1070
algun tipo 757
alguna manera 614
alguna parte 869
alguna vez 4414
algunas cosas 846
algunas de 541
algunas veces 547
alguno de 678
algunos de 1014
alla arriba 805
alla de 997
alli esta 715
alli y 653
alrededor de 1294
amigo de 1151
amigo mio 1142
amigo que 559
amigos de 570
amo a 792
amor de 1643
amor es 552
ano pasado 948
anos de 2225
anos despues 549
anos en 1131
anos que 1167
anos y 1507
ante el 622
antes de 15219
antes del 1160
antes que 1967
aparte de 606
aprender a 660
apuesto a 1129
aquellos que 726
aqui a 1466
aqui abajo 545
aqui ahora 584
aqui con 1144
aqui el 922
aqui en 3280
aqui es 1502
aqui esta 4727
aqui estamos 799
aqui estan 743
aqui estoy 1362
aqui hay 1412
aqui la 589
aqui mismo 769
aqui no 2456
aqui para 2807
aqui por 1657
aqui tiene 985
aqui tienes 1478
aqui un 667
aqui vamos 940
aqui viene 811
aqui y 3245
asegurate de 679
aseguro que 728
asi como 1544
asi de 1328
asi es 7189
asi esta 685
asi lo 807
asi me 861
asi no 1817
asi que 22791
asi se 1108
asunto de 864
aun asi 1414
aun esta 706
aun mas 715
aun no 4709
aunque no 1194
ay dios 1690
ayuda a 713
ayudame a 627
ayudar a 1564
ayude a 565
bajo control 613
bajo el 1246
bajo la 1021
base de 754
basta de 772
basta ya 672
bastante bien 555
bien a 964
bien ahora 598
bien aqui 597
bien bien 886
bien como 939
bien con 649
bien de 1286
bien el 828
bien en 1150
bien entonces 650
bien esta 983
bien gracias 702
bien hecho 1317
bien la 679
bien lo 888
bien me 544
bien no 1486
bien para 598
bien pero 1254
bien por 822
bien que 2102
bien senor 675
bien si 825
bien vamos 608
bien y 1519
bien ya 589
bienvenida a 626
bienvenido a 958
bienvenidos a 788
bolsa de 801
botella de 652
buen chico 819
buen dia 1894
buen hombre 648
buen trabajo 1893
buena idea 2308
buena suerte 2776
buenas noches 8369
buenas noticias 770
buenas tardes 1377
bueno bueno 558
bueno como 629
bueno de 556
bueno el 609
bueno en 856
bueno entonces 539
bueno es 1301
bueno eso 965
bueno esta 559
bueno lo 574
bueno me 865
bueno no 2798
bueno para 1409
bueno por 591
bueno que 1787
bueno si 1534
bueno y 742
bueno ya 1045
bueno yo 1057
buenos dias 5714
buscando a 920
buscar a 879
cabeza de 1031
cabeza y 582
cada dia 1422
cada uno 1971
cada vez 2727
caja de 926
camara de 654
cambiar de 831
cambio de 1281
camino a 1089
campo de 1333
cantidad de 678
capaz de 1808
cara de 1091
cargo de 837
carta de 562
casa a 908
casa con 641
casa de 4071
casa en 748
casa y 1702
casi me 964
caso de 1453
causa de 735
centro de 1197
cerca de 3141
cerca del 855
chica de 717
chica que 834
cientos de 965
cierra la 1189
cierto que 546
cinco anos 868
cinco minutos 1182
ciudad de 1035
claro que 7971
clase de 4374
club de 768
como a 1984
como de 706
como dice 673
como el 5587
como en 1692
como era 858
como es 3749
como esa 591
como ese 598
como esta 5445
como estan 942
como estas 5060
como este 1316
como fue 622
como funciona 724
como ha 691
como has 664
como la 3914
como las 1021
como le 1286
como lo 5801
como los 1920
como me 2345
como mi 880
como no 1335
como nosotros 590
como para 1602
como podria 584
como puede 1386
como puedes 1469
como puedo 902
como que 3008
como quieras 677
como sabes 1136
como se 7711
como sea 1094
como si 8056
como siempre 1073
como su 757
como te 6520
como todos 613
como tu 4908
como un 10207
como una 6075
como usted 1065
como va 1716
como voy 573
como yo 3053
compania de 647
con algo 578
con alguien 1867
con calma 942
con cuidado 980
con dos 632
con el 30349
con ella 6351
con ellas 590
con ellos 2626
con esa 1947
con ese 2082
con eso 3753
con esos 731
con esta 1521
con este 1972
con esto 2919
con la 17101
con las 4575
con lo 1918
con los 8436
con mas 667
con mi 5204
con mis 1651
con nadie 824
con nosotros 4021
con otro 636
con permiso 1140
con que 2350
con quien 2916
con su 6399
con sus 2447
con toda 623
con todo 2108
con todos 1093
con tu 4291
con tus 1286
con ud 1042
con un 11437
con una 7903
con usted 2648
con ustedes 828
con vida 714
confia en 1121
confiar en 1490
confio en 875
conmigo y 556
conoce a 1013
conocer a 1164
conoces a 1280
conoci a 1002
conozco a 1683
consejo de 541
contacto con 1142
contra de 763
contra el 1415
contra la 1226
contra los 779
control de 942
convertido en 722
convertirse en 597
convierte en 756
convirtio en 752
corazon de 704
cosa de 919
cosa es 678
cosa mas 988
cosa que 2141
cosas como 564
cosas de 1049
cosas en 863
cosas no 760
cosas que 3793
cosas y 617
cree que 6135
creemos que 900
creen que 1998
creer que 3372
crees que 12437
crei que 4012
creia que 2463
creo en 753
creo que 38446
cual es 8114
cuales son 701
cualquier cosa 2572
cualquier momento 799
cuando el 2449
cuando era 1348
cuando estaba 695
cuando este 589
cuando estoy 540
cuando fue 657
cuando la 2380
cuando las 544
cuando le 993
cuando llegue 1063
cuando lo 2243
cuando los 1104
cuando me 3107
cuando no 1536
cuando nos 1048
cuando se 3837
cuando te 2927
cuando tenia 605
cuando tu 571
cuando yo 1207
cuantas veces 873
cuanto a 843
cuanto mas 1007
cuanto me 670
cuanto te 674
cuanto tiempo 2771
cuantos anos 548
cuarto de 1226
cuatro anos 718
cuenta de 3195
cuenta que 1177
cuerpo de 810
cuestion de 1433
cuidado con 1722
culpa de 865
culpa mia 936
da igual 1520
da la 715
da un 548
dado cuenta 644
damas y 1350
dame el 1043
dame la 1133
dame tu 588
dame un 1571
dame una 681
dar la 555
dar un 1168
dar una 1195
das cuenta 833
date prisa 903
de a 1123
de acuerdo 17312
de agua 1719
de ahi 2887
de ahora 1021
de aire 594
de algo 1628
de alguien 1060
de algun 862
de alguna 1043
de alli 868
de amor 1488
de anos 3372
de aqui 13765
de armas 590
de arriba 717
de arte 585
de atras 695
de batalla 575
de beber 595
de cabeza 695
de cada 920
de cafe 754
de camino 563
de carne 748
de casa 1102
de cerca 602
de cinco 618
de comer 1412
de comida 652
de como 993
de compras 590
de control 1011
de cosas 1566
de credito 616
de cualquier 1174
de datos 597
de decir 1557
de defensa 996
de dia 568
de dias 865
de dinero 1498
de dios 3258
de dolares 1477
de donde 5518
de dos 1653
de drogas 584
de el 6606
de ella 3920
de ellas 1115
de ello 1627
de ellos 4404
de emergencia 1206
de encima 976
de encontrar 631
de energia 961
de entrar 579
de esa 3577
de esas 1822
de ese 3120
de eso 7972
de esos 2480
de esta 6305
de estar 2075
de estas 1095
de este 5822
de esto 5016
de estos 1815
de forma 667
de fuego 865
de gente 846
de gracias 645
de gran 548
de guerra 1521
de haber 1707
de hablar 1584
de hacer 2684
de hacerlo 909
de hambre 858
de hecho 3556
de hielo 611
de hierro 590
de hombre 686
de hombres 731
de honor 597
de horas 1128
de hoy 1532
de ia 617
de inmediato 1211
de ir 1160
de irse 541
de la 93152
de las 17159
de llegar 1303
de lo 10706
de los 30763
de madera 587
de malo 1061
de manana 612
de mas 775
de matar 795
de menos 1714
de mi 27849
de miedo 575
de miel 593
de mierda 2975
de millones 560
de minutos 758
de mis 3632
de moda 602
de modo 540
de morir 864
de muerte 825
de musica 685
de nada 3269
de nadie 739
de navidad 649
de negocios 758
de ninguna 977
de ninos 652
de no 2040
de noche 1444
de nosotros 3388
de nuestra 2265
de nuestras 809
de nuestro 1893
de nuestros 1273
de nueva 1228
de nuevo 7819
de opinion 628
de oro 1310
de otra 1205
de otro 985
de papa 576
de parte 552
de pasar 595
de paz 719
de pensar 773
de perra 672
de personas 970
de pie 1417
de poder 889
de policia 1144
de por 1052
de prensa 594
de primera 657
de pronto 905
de puta 4035
de que 41428
de quien 2651
de regreso 1752
de repente 2002
de salir 1239
de san 679
de sangre 1767
de seguridad 2285
de semana 1943
de ser 4700
de servicio 705
de si 726
de siempre 706
de su 16508
de suerte 677
de sus 5555
de te 559
de tener 1334
de ti 8088
de tiempo 1644
de toda 1097
de todas 3066
de todo 6876
de todos 4463
de tomar 615
de trabajo 1503
de tres 910
de tu 10530
de tus 2406
de uds 660
de un 18810
de una 13417
de uno 842
de unos 653
de usted 1324
de ustedes 1490
de vacaciones 874
de veces 677
de ver 1227
de veras 6078
de verdad 8984
de verte 984
de vez 1071
de viaje 563
de vida 2463
de vino 599
de vista 765
de vivir 617
de volver 804
de vuelo 638
de vuelta 2714
debajo de 1255
debajo del 574
debe de 1773
debe estar 1291
debe haber 1615
debe ser 3781
debemos irnos 540
deberia estar 1106
deberia haber 842
deberia ser 820
deberias estar 561
debes estar 600
debes ser 544
debido a 1008
debo hacer 946
debo ir 700
debo irme 1039
decia que 898
decir algo 905
decir con 1017
decir es 712
decir eso 1410
decir nada 710
decir no 630
decir que 6056
decirle a 778
decirle que 1125
decirme que 907
decirte algo 811
decirte que 1010
deja de 2733
deja que 2135
dejame en 822
dejame ver 1124
dejar de 1716
dejar que 1713
dejare que 713
deje de 894
deje que 908
dejes que 1015
dejo de 555
del agua 634
del amor 829
del ano 842
del auto 888
del bosque 1307
del camino 659
del cielo 680
del coche 645
del crimen 681
del cuerpo 551
del dia 1209
del ejercito 643
del equipo 606
del estado 629
del fbi 1026
del gobierno 853
del grupo 621
del hombre 850
del hotel 577
del mar 612
del mundo 4259
del norte 714
del otro 990
del pais 793
del partido 650
del planeta 580
del pueblo 1017
del que 959
del senor 594
del siglo 575
del sol 579
del sr 1159
del sur 1164
del tiempo 1020
del todo 726
del trabajo 768
del universo 654
delante de 1243
demasiado tarde 1654
demonios es 617
dentro de 5935
dentro del 845
departamento de 922
depende de 1450
derecho a 1996
desde aqui 868
desde cuando 949
desde el 3358
desde entonces 793
desde hace 1637
desde la 1707
desde luego 1697
desde que 4331
despues de 11770
despues del 1412
detras de 3226
di cuenta 1174
dia de 3183
dia en 1133
dia que 921
dia y 925
diablos es 740
dias de 900
dias y 571
dice el 552
dice que 8874
dicen que 3959
dices que 1504
dicho eso 617
dicho que 4001
diciendo que 1697
diez anos 982
diez minutos 783
dificil de 1069
diga que 776
digale que 717
digamos que 889
digas eso 701
digas nada 581
digas que 1054
digo en 582
digo que 3051
dije a 927
dije que 7357
dijeron que 2040
dijiste que 3666
dijo el 747
dijo eso 571
dijo que 10680
dile a 1344
dile que 2092
diles que 761
dime que 1759
dinero a 561
dinero de 867
dinero en 872
dinero para 1186
dinero que 661
dinero y 1151
dio un 623
dios me 571
dios mio 10948
dios no 890
dios que 1298
dios santo 627
dire a 624
dire algo 551
dire que 1060
director de 563
diria que 1507
dispuesto a 973
dolor de 725
donde diablos 591
donde el 635
donde es 744
donde esta 16520
donde estaba 754
donde estabas 809
donde estamos 1064
donde estan 3070
donde estas 2500
donde estoy 757
donde has 978
donde la 1002
donde lo 1028
donde los 661
donde no 541
donde se 1927
donde te 718
donde va 635
donde vamos 774
donde vas 1558
dos anos 1550
dos de 863
dos dias 1544
dos hombres 560
dos horas 1059
dos meses 610
dos minutos 833
dos personas 646
dos semanas 1117
dos tres 1390
dos veces 1578
dos y 547
dr jones 645
dueno de 567
durante anos 1041
durante el 1023
durante la 1130
durante un 683
ee uu 1149
el aeropuerto 608
el agente 787
el agua 3072
el aire 1673
el alma 768
el amor 5262
el anillo 678
el ano 2050
el area 621
el arma 1953
el asesinato 631
el asesino 1406
el asunto 979
el ataque 700
el auto 2898
el autobus 833
el avion 1226
el baile 624
el banco 734
el bano 1192
el bar 841
el barco 1243
el bebe 1000
el bien 846
el bosque 1440
el boton 653
el brazo 1171
el cafe 843
el cambio 572
el camino 2991
el campo 1636
el capitan 2059
el caso 2085
el centro 1751
el cerebro 1043
el chico 2011
el cielo 2031
el cine 631
el cinturon 677
el club 824
el coche 2428
el color 607
el comandante 945
el consejo 777
el control 1355
el corazon 2606
el coronel 1044
el crimen 575
el cuarto 1523
el cuello 1152
el cuerpo 2577
el culo 2268
el de 4707
el dedo 592
el del 833
el departamento 728
el derecho 664
el desayuno 561
el desierto 820
el destino 934
el dia 6667
el diablo 697
el dinero 8314
el director 907
el doctor 1870
el dolor 1250
el domingo 672
el dr 3058
el dueno 693
el edificio 1063
el ejercito 1265
el emperador 761
el en 567
el enemigo 786
el equipo 1873
el era 852
el es 4831
el escenario 625
el espacio 1157
el espiritu 911
el esta 2100
el estaba 620
el estado 896
el estilo 584
el estomago 568
el examen 598
el favor 546
el fbi 679
el fin 1872
el final 1556
el fondo 1172
el fuego 1377
el futuro 1791
el general 1056
el gobierno 1416
el gran 1917
el grupo 903
el hecho 1060
el hermano 616
el hijo 1426
el hombre 5197
el honor 706
el hospital 1455
el hotel 1102
el infierno 1066
el informe 766
el jardin 610
el jefe 1799
el juego 1705
el juez 762
el juicio 745
el la 796
el lado 814
el le 628
el libro 1432
el lo 1196
el lugar 2704
el lunes 839
el maestro 565
el mal 1094
el maldito 876
el mar 1291
el mas 1833
el matrimonio 586
el mayor 884
el me 1934
el medico 731
el medio 830
el mejor 3487
el mensaje 836
el miedo 608
el mio 1624
el mismo 4403
el momento 3718
el muchacho 565
el mundo 11062
el negocio 1086
el nino 1238
el no 5031
el nombre 2818
el norte 583
el nuevo 1248
el numero 2448
el objetivo 591
el ojo 701
el otro 3651
el padre 1839
el pais 985
el papel 827
el parque 561
el partido 896
el pasado 1162
el pasillo 584
el paso 575
el pecho 666
el pelo 1845
el peor 574
el pequeno 734
el periodico 763
el perro 868
el piso 1171
el placer 565
el plan 1243
el planeta 1170
el poder 1949
el precio 935
el premio 555
el presidente 1717
el primer 2924
el primero 1431
el principe 561
el principio 1020
el problema 3242
el proceso 620
el profesor 753
el programa 1295
el proximo 1338
el publico 709
el pueblo 1529
el puente 1328
el punto 1256
el que 9745
el reloj 576
el resto 4070
el resultado 560
el rey 1776
el rio 978
el sabado 845
el se 1882
el secreto 638
el segundo 961
el senor 2380
el servicio 716
el sexo 881
el show 562
el siguiente 866
el sistema 1381
el sol 1935
el solo 657
el sonido 688
el sr 7377
el suelo 1158
el sueno 695
el suyo 571
el tambien 569
el te 1265
el teatro 616
el techo 575
el telefono 2531
el tema 902
el teniente 613
el tiempo 7774
el tiene 1031
el tio 1083
el tipo 3348
el trabajo 3631
el trasero 1052
el trato 738
el tren 1388
el tuyo 739
el ultimo 3028
el unico 3718
el universo 652
el uno 848
el verano 571
el verdadero 593
el viaje 989
el viejo 1245
el viento 1257
el viernes 653
el vino 612
el vuelo 651
el y 1837
ella era 758
ella es 3750
ella esta 1740
ella le 621
ella lo 1024
ella me 1354
ella no 3316
ella se 1608
ella te 550
ella tiene 664
ella y 935
ellos no 1364
ellos se 564
ellos son 810
empece a 676
empezando a 706
empezar a 725
empezo a 1175
empieza a 1206
en absoluto 1474
en algo 1450
en algun 1926
en alguna 786
en anos 984
en busca 560
en cada 986
en camino 1227
en casa 5470
en caso 675
en contacto 939
en contra 1226
en cualquier 1822
en cuando 1200
en cuanto 3286
en cuenta 671
en dia 735
en donde 713
en dos 1630
en ei 555
en el 80185
en ella 1249
en ello 1174
en esa 2375
en ese 4222
en eso 2590
en esta 5318
en estas 555
en este 8745
en esto 2243
en estos 917
en fin 1117
en forma 572
en la 69113
en las 8542
en lo 3835
en londres 746
en los 10083
en lugar 978
en marcha 1294
en medio 1670
en mi 17187
en minutos 1467
en mis 1765
en nada 671
en nombre 799
en nuestra 1257
en nuestro 1188
en nueva 1206
en orden 568
en otra 968
en otro 1255
en paris 1077
en particular 543
en paz 4050
en peligro 1193
en posicion 635
en primer 703
en problemas 969
en que 8930
en realidad 5110
en secreto 547
en segundos 708
en serio 10286
en su 12320
en sus 2776
en ti 2710
en toda 1111
en todas 1158
en todo 2218
en todos 963
en tres 552
en tu 7072
en tus 1541
en un 21631
en una 14592
en uno 623
en unos 745
en verdad 956
en vez 1448
en vivo 704
enamorada de 632
enamorado de 1056
encantado de 798
encima de 1229
encontrar a 1342
encontrar un 620
encontrar una 554
entiendo que 758
entonces el 738
entonces es 618
entonces me 784
entonces no 2055
entonces por 1340
entonces que 2141
entra en 557
entrar a 850
entrar en 1492
entre el 831
entre la 737
entre las 896
entre los 1419
entre nosotros 1383
entre tu 543
entro en 557
equipo de 1533
era como 847
era de 1223
era el 4022
era hora 587
era la 2351
era lo 909
era mas 576
era mi 1583
era muy 1311
era solo 570
era su 1088
era tan 856
era un 6617
era una 3910
era yo 557
eras un 573
eres como 603
eres de 739
eres el 3647
eres la 1876
eres mi 1799
eres muy 1781
eres tan 1487
eres tu 3937
eres un 8387
eres una 2851
es a 1135
es algo 3909
es asi 4736
es asunto 984
es bastante 1011
es buena 1224
es bueno 3661
es casi 605
es cierto 5928
es como 8460
es correcto 795
es cuando 597
es culpa 1241
es de 6608
es decir 1604
es del 759
es demasiado 2988
es diferente 788
es dificil 2256
es divertido 725
es donde 1574
es el 34453
es ella 1124
es en 1309
es esa 1535
es ese 2534
es eso 8599
es esta 1511
es este 2038
es esto 5507
es exactamente 986
es extrano 720
es facil 1851
es fantastico 705
es genial 1888
es gracioso 970
es hermoso 653
es hora 3000
es horrible 743
es igual 761
es importante 1862
es imposible 2110
es increible 1958
es inutil 561
es justo 1372
es la 25166
es lo 19490
es malo 707
es maravilloso 955
es mas 4947
es mejor 3482
es mi 14582
es mia 788
es mio 1637
es mucho 1812
es muy 12184
es nada 2076
es necesario 1561
es no 890
es normal 583
es nuestra 1589
es nuestro 1952
es otra 660
es para 5104
es parte 952
es peligroso 779
es perfecto 710
es por 4199
es porque 1436
es posible 3242
es que 17612
es real 779
es realmente 1049
es ridiculo 988
es sobre 681
es solo 5754
es su 6438
es suficiente 1979
es tan 6563
es tarde 916
es todo 8855
es tu 8272
es tuyo 796
es ud 1311
es un 47886
es una 34746
es uno 1387
es usted 3233
es verdad 5533
esa chica 1080
esa cosa 1685
esa es 5197
esa gente 891
esa manera 726
esa mierda 1210
esa mujer 1183
esa no 853
esa noche 1068
esas cosas 1985
ese caso 689
ese chico 1133
ese dia 698
ese dinero 576
ese era 575
ese es 5891
ese hombre 1953
ese momento 928
ese no 995
ese tipo 2811
eso a 877
eso creo 721
eso de 1506
eso en 996
eso era 801
eso es 28051
eso espero 702
eso esta 1588
eso fue 2692
eso le 940
eso lo 2417
eso me 3132
eso no 10044
eso por 701
eso que 2242
eso se 1407
eso seria 769
eso si 946
eso significa 1128
eso te 1535
eso y 737
eso ya 672
esos tipos 685
especie de 1554
espera a 617
espera espera 891
espera que 655
espera un 2869
esperaba que 816
esperando a 609
esperar a 785
espere un 755
espero que 6845
espiritu del 749
esposa y 543
esta a 2802
esta ahi 2417
esta al 828
esta alli 810
esta aqui 6272
esta bajo 568
esta bien 31675
esta buscando 613
esta casa 1179
esta cerca 541
esta chica 556
esta ciudad 985
esta claro 1023
esta con 1316
esta cosa 1531
esta de 1544
esta diciendo 925
esta el 5376
esta ella 549
esta en 14272
esta es 8416
esta esperando 773
esta fuera 859
esta gente 1182
esta hablando 1137
esta haciendo 3296
esta hecho 687
esta la 3531
esta lista 609
esta listo 1141
esta lleno 899
esta loco 1404
esta mal 2220
esta manana 3038
esta mas 566
esta mejor 696
esta mi 1806
esta mierda 1268
esta muerta 989
esta muerto 3379
esta mujer 704
esta muy 3431
esta nave 642
esta no 852
esta noche 12083
esta pasando 3957
esta por 1466
esta seguro 814
esta semana 555
esta su 917
esta tan 1156
esta tarde 1283
esta todo 1826
esta tu 1732
esta un 614
esta usted 948
esta vez 3165
esta vivo 1054
estaba a 578
estaba ahi 612
estaba alli 598
estaba aqui 758
estaba con 618
estaba en 4399
estaba haciendo 592
estaba muy 760
estaba pensando 1285
estaba tan 658
estabas en 552
estacion de 573
estado aqui 723
estado de 1248
estado en 1724
estado pensando 648
estados unidos 1285
estamos a 1222
estamos aqui 1731
estamos bien 589
estamos en 3906
estamos hablando 756
estamos haciendo 795
estamos listos 827
estamos muy 560
estan a 547
estan aqui 1425
estan bien 929
estan en 2969
estan haciendo 1291
estan las 892
estan los 1308
estan muertos 671
estan todos 937
estar a 553
estar ahi 581
estar aqui 2139
estar bien 1079
estar con 989
estar en 3317
estara bien 887
estara en 546
estare en 777
estas a 585
estas ahi 1052
estas aqui 1726
estas bien 7125
estas bromeando 674
estas cosas 1623
estas de 873
estas diciendo 1421
estas en 2782
estas hablando 1907
estas haciendo 5240
estas listo 764
estas loca 708
estas loco 2234
estas muy 803
estas pensando 680
estas segura 905
estas seguro 1513
estas son 735
estas tan 726
este ano 884
este asunto 905
este caso 1202
este chico 580
este en 800
este es 9980
este hombre 2302
este lugar 3206
este momento 1820
este mundo 1392
este no 1123
este pais 930
este planeta 626
este pueblo 579
este sitio 652
este tipo 2597
este trabajo 704
esto a 1299
esto de 906
esto en 1109
esto es 16816
esto esta 937
esto lo 657
esto me 977
esto no 6637
esto para 780
esto pero 585
esto por 850
esto se 1356
esto te 711
esto va 725
esto y 920
estos dias 598
estos son 1214
estoy a 853
estoy aqui 3395
estoy bien 4671
estoy buscando 787
estoy cansado 729
estoy con 763
estoy de 2230
estoy diciendo 1010
estoy en 4447
estoy esperando 634
estoy hablando 1331
estoy haciendo 1541
estoy harto 1010
estoy listo 912
estoy loco 640
estoy muy 2177
estoy pensando 734
estoy segura 1819
estoy seguro 3671
estoy tan 1432
estoy tratando 849
estoy un 570
estuve en 736
estuvo en 646
exactamente lo 974
falta de 899
favor de 585
favor no 2497
feliz cumpleanos 803
feliz de 618
feliz navidad 863
fiesta de 1094
fin de 2954
fin del 615
final de 1321
final del 704
flota estelar 665
forma de 3411
forma en 794
foto de 615
frente a 1510
fue a 2023
fue como 675
fue de 600
fue el 2744
fue en 895
fue eso 1226
fue hace 711
fue la 2039
fue lo 1356
fue mi 1074
fue muy 1215
fue por 760
fue que 593
fue tan 625
fue un 4733
fue una 2885
fuente de 542
fuera de 5357
fuera del 1102
fuera por 595
fuera un 712
fui a 1812
fui yo 944
fuimos a 553
fuiste a 542
fuiste tu 585
ganas de 1282
gente de 1365
gente en 543
gente no 905
gente que 2299
gente se 864
goa uld 733
gracias a 3755
gracias por 6541
gracias senor 1322
gran cosa 583
grande que 703
grupo de 1382
gusta el 1383
gusta la 1303
gusta que 834
gustan las 1121
gustan los 1459
gustaria que 1200
ha acabado 649
ha cambiado 959
ha dado 1214
ha de 948
ha dejado 783
ha desaparecido 551
ha dicho 3251
ha estado 3689
ha habido 1137
ha hecho 3360
ha ido 2480
ha llamado 721
ha llegado 1805
ha muerto 1116
ha ocurrido 868
ha oido 574
ha pasado 4107
ha perdido 703
ha salido 703
ha sido 8589
ha tenido 1235
ha terminado 1081
ha venido 1380
ha visto 2010
ha vuelto 1640
haber estado 609
haber hecho 705
haber sido 1751
haber un 550
haber una 720
habia hecho 592
habia sido 597
habia un 1122
habia una 1016
habia visto 1566
habla con 703
habla de 782
habla el 565
hablado con 794
hablamos de 592
hablando con 1015
hablando de 2397
hablar con 6550
hablar conmigo 579
hablar contigo 2561
hablar de 3964
hablare con 663
hable con 1329
hablo con 608
hablo de 1183
hablo en 728
hace anos 2741
hace aqui 584
hace dos 1144
hace falta 1646
hace mas 630
hace mucho 2461
hace poco 545
hace que 1145
hace sentir 586
hace tiempo 964
hace tres 645
hace un 2492
hace una 870
hace unos 811
hacer algo 2711
hacer con 1196
hacer de 549
hacer el 1560
hacer es 1059
hacer eso 2889
hacer esto 2438
hacer la 747
hacer lo 1829
hacer nada 1964
hacer por 710
hacer que 1988
hacer un 2073
hacer una 2378
haces aqui 2202
hacia el 2216
hacia la 1384
haciendo aqui 1493
haciendo esto 559
hagas eso 649
han dado 658
han dicho 880
han estado 767
han hecho 1230
han ido 759
han pasado 659
han sido 1455
han visto 745
hare lo 800
hare que 606
harto de 888
has dado 543
has dicho 1807
has estado 3131
has hecho 3312
has oido 1315
has perdido 581
has sido 952
has tenido 857
has venido 794
has visto 3252
has vuelto 892
hasta ahora 1547
hasta aqui 1320
hasta el 4035
hasta la 2491
hasta las 753
hasta los 668
hasta luego 1568
hasta manana 873
hasta que 9609
hay algo 4129
hay alguien 2118
hay algun 941
hay alguna 684
hay de 2663
hay dos 770
hay en 1389
hay gente 658
hay mas 1683
hay mucha 579
hay muchas 608
hay mucho 866
hay muchos 884
hay nada 3861
hay nadie 1249
hay ningun 730
hay ninguna 625
hay otra 960
hay otro 545
hay problema 1671
hay que 8021
hay tiempo 1060
hay un 8072
hay una 6378
haz lo 1101
haz que 622
he conocido 666
he dado 835
he de 584
he decidido 593
he dicho 4567
he encontrado 964
he estado 4575
he hablado 549
he hecho 3600
he leido 540
he oido 2448
he pasado 716
he pensado 974
he perdido 1008
he podido 646
he querido 549
he sido 1525
he tenido 2153
he terminado 541
he traido 637
he venido 1571
he visto 5649
he vuelto 561
hecho de 1313
hecho nada 965
hecho un 868
hemos estado 858
hemos hecho 833
hemos llegado 631
hemos tenido 708
hemos visto 686
hija de 872
hijo de 5454
hijo mio 542
hijos de 908
historia de 1622
hizo un 646
hola carino 672
hola como 589
hola que 542
hola soy 945
hombre con 643
hombre de 2266
hombre en 723
hombre es 906
hombre muy 540
hombre no 794
hombre que 3336
hombre y 773
hombres de 779
hombres que 790
hombres y 622
honor de 570
hora de 5172
hora es 990
horas de 626
hoy en 1176
hoy es 1056
hoy no 959
hubiera sido 610
hubo un 990
hubo una 594
iba a 7254
ibamos a 991
iban a 940
ibas a 1421
idea de 3316
ido a 1290
igual que 2802
imagino que 703
importa lo 1117
importa que 758
importa si 1225
importa un 606
importante es 623
importante para 901
importante que 985
intencion de 575
invito a 738
io que 2019
ir a 10611
ir al 2779
ir con 790
ir de 700
ir por 688
ira a 736
iras a 665
ire a 2384
iremos a 938
irme a 611
jefe de 1258
juego de 1127
jugar con 654
junto a 1802
junto al 687
junto con 580
juro por 566
juro que 1025
justo a 569
justo en 586
la abuela 651
la academia 716
la atencion 771
la ayuda 685
la banda 751
la base 1231
la basura 785
la batalla 857
la biblioteca 709
la bienvenida 635
la boca 2780
la boda 1325
la bolsa 1234
la bomba 1156
la buena 647
la cabeza 7914
la caja 1535
la calle 4274
la calma 549
la cama 4227
la camara 1576
la camioneta 681
la cancion 588
la capitan 608
la cara 3360
la carcel 2766
la carne 770
la carrera 849
la carretera 772
la carta 905
la casa 7784
la causa 794
la cena 1804
la ceremonia 590
la chica 3034
la cia 562
la ciencia 615
la cima 563
la cinta 1022
la ciudad 5817
la clase 1449
la cocina 1699
la colina 573
la comida 1842
la compania 1610
la computadora 676
la corte 1187
la cosa 1575
la costa 904
la cual 671
la cuenta 1433
la cuestion 604
la culpa 1158
la dama 627
la de 2542
la decision 566
la defensa 616
la del 616
la derecha 1824
la diferencia 918
la direccion 1006
la dra 618
la edad 731
la energia 591
la entrada 1028
la escalera 562
la escena 1056
la escuela 4213
la espada 606
la espalda 1737
la especia 1160
la esperanza 702
la esposa 787
la esquina 1050
la estacion 1780
la estrella 658
la fabrica 579
la familia 2802
la federacion 1002
la fiesta 2672
la flota 1360
la forma 1766
la foto 855
la frontera 943
la fuerza 1851
la galaxia 677
la garganta 571
la gente 12630
la gran 1334
la guardia 628
la guerra 4768
la ha 859
la habitacion 1885
la has 651
la he 1355
la hermana 625
la hija 843
la historia 3836
la hora 2535
la humanidad 969
la idea 2070
la iglesia 1423
la imagen 626
la india 613
la informacion 886
la investigacion 620
la isla 964
la izquierda 1976
la justicia 603
la lengua 819
la ley 2249
la libertad 1158
la linea 1632
la lista 1309
la llamada 607
la llave 1872
la lluvia 664
la luna 2344
la luz 3389
la madre 1914
la maldita 1120
la maleta 985
la manana 4305
la manera 1195
la mano 4034
la maquina 760
la marina 673
la mas 1300
la mayor 960
la mayoria 2321
la mejor 2524
la memoria 817
la mente 1315
la mesa 1940
la mia 1514
la mierda 2724
la mision 1431
la misma 4075
la mitad 2551
la montana 787
la muerte 5673
la mujer 2935
la musica 2204
la nada 888
la nariz 1249
la naturaleza 1253
la nave 3657
la nina 1311
la noche 9139
la novia 858
la nueva 988
la obra 881
la oficina 2290
la operacion 595
la oportunidad 1660
la orden 1266
la oscuridad 1378
la otra 2837
la palabra 1649
la pared 1159
la parte 1830
la pata 807
la paz 1116
la pelea 545
la pelicula 1398
la pelota 775
la pena 2007
la pequena 640
la persona 1155
la piedra 592
la piel 831
la pierna 738
la piscina 539
la pista 623
la pistola 1248
la playa 1282
la policia 7768
la politica 550
la posibilidad 614
la pregunta 1310
la prensa 1097
la presion 647
la primera 4973
la princesa 1125
la prision 621
la proxima 3188
la prueba 1052
la puerta 9443
la puta 801
la que 6587
la quiero 597
la radio 885
la razon 1837
la realidad 903
la red 661
la reina 1645
la resistencia 590
la respuesta 1479
la reunion 823
la ropa 1336
la sala 2248
la salida 630
la sangre 1962
la seccion 682
la secundaria 562
la segunda 1283
la seguridad 981
la semana 2712
la senal 1105
la senora 1554
la senorita 882
la siguiente 608
la silla 678
la situacion 1731
la sociedad 1035
la sra 3548
la srta 2475
la suerte 957
la superficie 896
la suya 949
la tarde 1302
la tele 948
la television 701
la tengo 807
la tercera 632
la tienda 1681
la tierra 6039
la tormenta 635
la torre 679
la transmision 645
la tripulacion 1180
la tumba 572
la tuya 963
la tv 690
la ultima 4691
la unica 4125
la unidad 583
la universidad 2470
la ventana 1771
la verdad 8592
la vez 1004
la vi 693
la victima 828
la vida 13583
la vieja 637
la violencia 563
la vista 1383
la voz 1395
la vuelta 1704
la zona 1626
lado de 1410
lado del 733
largo de 777
las armas 1586
las autoridades 565
las calles 833
las cartas 1074
las chicas 1938
las cosas 8589
las de 1426
las dos 1704
las drogas 721
las escaleras 703
las estrellas 910
las flores 755
las fotos 611
las fuerzas 777
las gracias 990
las horas 676
las llaves 1259
las luces 1128
las manos 3763
las montanas 664
las mujeres 3941
las ninas 626
las noches 1115
las noticias 945
las ordenes 725
las otras 806
las palabras 789
las peliculas 713
las personas 1605
las piedras 1068
las piernas 1128
las preguntas 553
las pruebas 879
las puertas 1204
las que 1791
las reglas 1344
las tres 681
las tropas 554
las ultimas 560
las vegas 1662
lastima que 592
le da 871
le dare 842
le di 1029
le dice 625
le digas 580
le digo 1133
le dije 3873
le dijiste 932
le dijo 1306
le dio 972
le dire 1292
le doy 752
le esta 614
le estoy 581
le gusta 3109
le gustaba 544
le gustan 764
le gustaria 1062
le gusto 624
le ha 2442
le hace 639
le han 1018
le has 985
le he 2440
le hizo 590
le importa 2316
le parece 1266
le pasa 1672
le paso 1237
le pido 569
le puedo 581
le va 1295
le voy 860
lejos de 1404
les dije 1053
les dire 546
les gusta 966
libre de 574
libro de 989
linea de 762
lista de 1111
lista para 772
listo para 2008
listos para 1276
llama a 1512
llamar a 2011
llamare a 684
llame a 1203
llamo a 836
llega a 782
llegado a 858
llegamos a 616
llegar a 2893
llegar al 766
llegar tarde 756
llego a 1175
llegue a 1162
llena de 1359
lleno de 1957
lleva a 841
llevar a 1114
llevare a 738
lleve a 693
llevo a 1307
lo agradezco 603
lo cierto 642
lo conoces 545
lo conozco 904
lo contrario 842
lo correcto 966
lo creo 2725
lo cual 1039
lo de 5059
lo deje 620
lo dejo 648
lo del 1415
lo demas 793
lo dice 955
lo dices 1109
lo diga 629
lo digas 716
lo digo 1746
lo dije 2417
lo dijiste 922
lo dijo 1487
lo dire 1318
lo dudo 730
lo encontre 678
lo entiendes 989
lo entiendo 2178
lo era 674
lo eres 718
lo es 3909
lo esta 1535
lo estas 1135
lo estoy 2201
lo ha 3280
lo habia 1320
lo habria 586
lo hace 1922
lo hacemos 768
lo hacen 1078
lo haces 1794
lo haga 1248
lo hagas 1652
lo hago 1826
lo han 1454
lo hara 1338
lo haras 1116
lo hare 4679
lo haremos 1066
lo haria 1318
lo has 3284
lo he 5512
lo hemos 999
lo hice 3466
lo hicieron 696
lo hicimos 640
lo hiciste 1828
lo hizo 2887
lo hubiera 662
lo importante 793
lo juro 1740
lo lamento 1727
lo llevo 720
lo mas 3588
lo mato 673
lo mejor 4572
lo menos 2084
lo mismo 5515
lo necesito 681
lo peor 1024
lo posible 690
lo primero 767
lo prometo 1449
lo puedes 670
lo puedo 2260
lo que 103555
lo quiere 575
lo quieres 588
lo quiero 1225
lo recuerdo 757
lo ruego 567
lo sabe 2738
lo sabemos 719
lo saben 617
lo sabes 3899
lo sabia 2200
lo sabias 806
lo se 24081
lo siento 23784
lo soy 1096
lo suficiente 1198
lo tanto 885
lo tenemos 783
lo tengo 2690
lo tiene 1078
lo tienes 1189
lo ultimo 787
lo unico 4086
lo va 607
lo vas 665
lo ve 624
lo veo 1547
lo ves 1542
lo vi 1791
lo vio 605
lo voy 1685
los alemanes 624
los amigos 580
los angeles 1982
los animales 746
los anos 1977
los arboles 811
los brazos 560
los chicos 2028
los datos 554
los de 1864
los dedos 775
los demas 3562
los detalles 900
los dias 2215
los dientes 856
los dioses 658
los dos 5335
los ee 661
los estados 732
los grandes 590
los guardias 571
los he 548
los hechos 869
los hombres 5158
los huevos 613
los humanos 1493
los libros 653
los mas 673
los mejores 1238
los mios 561
los mismos 625
los muchachos 588
los muertos 938
los negros 543
los ninos 3885
los nombres 556
los nuestros 608
los numeros 837
los ojos 4712
los otros 2423
los padres 768
los pantalones 823
los periodicos 590
los perros 813
los pies 1193
los policias 574
los primeros 726
los problemas 630
los que 5462
los rusos 805
los sistemas 611
los soldados 600
los tipos 587
los tres 1054
los ultimos 1499
los viejos 704
los zapatos 687
luego de 915
luego me 694
luego se 673
luego te 575
lugar de 1858
lugar donde 1066
lugar en 759
lugar es 576
lugar para 1007
luna de 592
luz de 771
madre de 1195
madre y 886
mal que 704
mala suerte 896
malas noticias 641
maldita sea 3965
mama no 739
mama y 686
manana a 1059
manana en 725
manana por 931
manana y 556
manera de 2161
manera que 551
mano de 662
manos de 1082
mas a 959
mas alla 1622
mas alto 991
mas bien 1016
mas cerca 842
mas de 6365
mas dificil 687
mas en 1050
mas facil 1354
mas fuerte 1416
mas grande 2367
mas grandes 554
mas importante 1594
mas me 628
mas o 1220
mas para 621
mas por 642
mas que 9009
mas rapido 1889
mas tarde 3387
mas te 749
mas tiempo 1153
mas vale 1002
mas y 1187
matado a 904
matar a 2803
mataron a 809
mate a 767
mato a 2322
mayoria de 1530
me acuerdo 1440
me alegra 1906
me alegro 3537
me amas 696
me case 563
me conoces 774
me da 3349
me dan 745
me das 1335
me debes 621
me deja 570
me dejas 636
me dejes 729
me dejo 784
me di 1256
me dice 1287
me dicen 558
me dices 1167
me dieron 842
me diga 691
me digas 1955
me dijeron 1114
me dijiste 1541
me dijo 4576
me dio 1919
me doy 682
me duele 977
me encanta 2888
me encantan 591
me encantaria 1625
me encargare 584
me encargo 768
me entiendes 959
me equivoco 683
me equivoque 566
me esta 2834
me estaba 821
me estan 676
me estas 2412
me estoy 2337
me fui 761
me gusta 10324
me gustan 1741
me gustaria 5815
me gustas 730
me gusto 883
me ha 5993
me habia 1262
me hace 1868
me haces 928
me hagas 1044
me han 2498
me has 3057
me he 3947
me hizo 1205
me hubiera 614
me imagino 616
me importa 4830
me interesa 1212
me ire 1263
me la 1725
me las 856
me llamo 3153
me llevo 723
me lo 9586
me molesta 587
me muero 785
me oyes 1358
me parece 4055
me parecio 849
me paso 590
me permite 737
me pidio 931
me pone 615
me preguntaba 1027
me pregunto 2422
me preocupa 1025
me puede 704
me puedes 907
me puedo 861
me queda 814
me quedare 1055
me quede 1041
me quedo 1287
me quiere 685
me quieres 946
me recuerda 709
me refiero 2109
me senti 779
me siento 5484
me sorprende 657
me temo 2424
me tengo 1068
me toca 545
me toques 560
me va 1440
me van 647
me vas 1252
me vaya 745
me veo 547
me voy 7004
media hora 1151
medio de 1458
mejor amigo 1128
mejor de 1288
mejor no 758
mejor para 874
mejor que 9119
menos de 1443
menos mal 541
menos que 2947
metido en 630
mi abogado 651
mi abuela 631
mi amiga 760
mi amigo 2408
mi amor 1795
mi auto 676
mi cabeza 978
mi camino 698
mi casa 3101
mi cliente 597
mi corazon 2087
mi cuerpo 776
mi culpa 988
mi dinero 1076
mi dios 751
mi es 574
mi esposa 3317
mi esposo 1051
mi familia 1898
mi gente 562
mi habitacion 582
mi hermana 1937
mi hermano 2926
mi hija 2364
mi hijo 3799
mi lado 677
mi madre 4936
mi mama 1723
mi mano 856
mi marido 1328
mi me 2064
mi mejor 1142
mi mente 887
mi mismo 1087
mi mujer 2123
mi no 1902
mi nombre 2956
mi novia 576
mi oficina 982
mi opinion 689
mi padre 7117
mi papa 1649
mi parte 1022
mi primer 697
mi propia 817
mi propio 719
mi que 708
mi querido 572
mi senor 1275
mi tambien 1171
mi tio 929
mi trabajo 2473
mi vida 7861
mi y 1437
miedo a 597
miedo de 1734
miembro de 602
mientras tanto 880
mierda de 723
mil dolares 1016
miles de 1381
millon de 1372
millones de 2391
minutos para 935
mira a 1053
mira el 607
mira eso 679
mira esto 1675
mira lo 1304
mira no 597
mira que 886
mira quien 605
mis amigos 1543
mis cosas 599
mis hijos 843
mis hombres 805
mis manos 791
mis ojos 873
mis padres 1524
mismo que 1070
mismo tiempo 769
mitad de 1717
modo de 805
modo que 563
momento de 1377
momento en 781
momento para 651
monton de 2162
muad dib 944
mucha gente 1381
muchas cosas 1570
muchas gracias 3940
muchas veces 652
mucho a 595
mucho de 1273
mucho dinero 1019
mucho en 902
mucho gusto 1011
mucho mas 3146
mucho mejor 1444
mucho para 703
mucho que 2104
mucho tiempo 5244
muchos anos 558
muchos de 543
muerte de 1310
mujer de 991
mujer que 1295
mujer y 745
mundo de 1004
mundo es 546
murio en 676
muy amable 1349
muy bien 22463
muy bonito 712
muy buen 647
muy buena 1296
muy bueno 1637
muy cerca 634
muy dificil 875
muy duro 575
muy feliz 596
muy fuerte 585
muy gracioso 678
muy grande 575
muy importante 1473
muy lejos 980
muy mal 1213
muy muy 808
muy poco 558
muy pronto 916
muy rapido 574
muy tarde 719
nada a 667
nada de 6922
nada en 1525
nada malo 585
nada mas 5511
nada para 934
nada por 705
nada que 5227
nada sobre 554
nadie en 731
nadie le 833
nadie lo 941
nadie mas 1501
nadie me 1287
nadie puede 966
nadie que 673
nadie sabe 788
nadie se 1438
nadie te 923
nave de 581
necesidad de 690
necesita un 901
necesitamos un 578
necesito hablar 637
necesito que 1564
necesito tu 599
necesito un 1854
necesito una 752
new york 714
ni a 1016
ni de 756
ni el 742
ni en 565
ni hablar 557
ni idea 1094
ni la 614
ni lo 671
ni nada 568
ni se 619
ni siquiera 7527
ni un 1640
ni una 1742
ningun lado 568
ningun problema 751
ninguna manera 669
ninguna parte 944
ninguno de 1219
no a 1604
no como 1081
no con 679
no conozco 882
no cree 808
no crees 1762
no creo 6598
no de 1528
no debe 1258
no debemos 568
no deberia 1855
no deberiamos 584
no deberias 1235
no debes 1144
no debo 561
no dejes 1168
no digas 1731
no dije 782
no el 1617
no en 2365
no entiende 569
no entiendes 868
no entiendo 2968
no era 4798
no eres 4429
no es 59389
no eso 667
no espera 621
no esta 12783
no estaba 2801
no estabas 642
no estamos 1813
no estan 1972
no estaria 588
no estas 3265
no este 814
no estoy 8888
no existe 1640
no fue 4557
no fuera 908
no fui 840
no funciona 1116
no gracias 3066
no ha 5014
no haber 732
no habia 2775
no hables 758
no hablo 651
no habra 1503
no habria 815
no hace 1704
no hagas 1636
no hago 575
no han 1154
no has 2290
no hay 23649
no haya 889
no he 5486
no hemos 1621
no hice 696
no hubiera 845
no hubo 646
no iba 702
no importa 5093
no io 1097
no ire 713
no la 7263
no las 1269
no le 14539
no les 3317
no lo 49341
no los 3018
no mas 1567
no me 51852
no mucho 640
no necesita 612
no necesitas 809
no necesito 1766
no no 21830
no nos 6901
no olvides 693
no os 1563
no para 1296
no parece 990
no pasa 1935
no pero 2290
no pienso 1044
no podemos 6432
no podia 2715
no podra 564
no podria 1920
no por 2689
no porque 584
no pude 1757
no pudo 925
no pueda 623
no puede 10045
no pueden 2844
no puedes 9475
no puedo 28416
no que 1281
no queda 622
no queremos 1166
no queria 2776
no quiere 2691
no quieren 698
no quieres 3173
no quiero 16148
no quise 1037
no recuerdo 1027
no sabe 2768
no sabemos 1412
no saben 1076
no sabes 3514
no sabia 3925
no se 55192
no sea 1993
no seas 2515
no senor 1962
no ser 1149
no sera 1985
no seria 1317
no si 893
no siempre 692
no significa 1204
no sirve 751
no solo 3356
no somos 1397
no son 4815
no soy 8614
no tan 775
no te 42531
no tenemos 4307
no tener 699
no tenga 540
no tengas 761
no tengo 12076
no tenia 2796
no tiene 10037
no tienen 2434
no tienes 6611
no todos 642
no tu 1171
no tuve 660
no un 912
no una 589
no va 3148
no vale 668
no vamos 1593
no van 758
no vas 2428
no vayas 608
no veo 1967
no ves 905
no volvera 550
no voy 4825
no vuelvas 600
no ya 576
no yo 1932
noche de 1051
noche en 1207
noche no 610
noche y 773
nombre de 2447
nombre del 831
nombre es 2198
nos conocemos 665
nos conocimos 645
nos esta 751
nos estamos 557
nos estan 622
nos ha 1388
nos han 1084
nos hemos 1110
nos iremos 633
nos lo 936
nos queda 624
nos quedamos 577
nos va 693
nos vamos 3330
nos vemos 4051
nos veremos 816
nosotros no 1440
nosotros y 626
noticias de 542
nuestras vidas 784
nuestro amigo 574
nueva york 3387
numero de 1757
numero uno 590
nunca ha 667
nunca habia 1253
nunca has 683
nunca he 2113
nunca la 667
nunca le 762
nunca lo 2431
nunca mas 1373
nunca me 2821
nunca nos 546
nunca pense 590
nunca se 2273
nunca te 2069
o a 1258
o algo 3248
o de 1047
o dos 793
o el 1259
o en 952
o es 689
o la 1138
o lo 1141
o me 571
o menos 1217
o no 5055
o que 2113
o se 695
o sea 1598
o si 1465
o te 1595
o temprano 569
o un 1454
o una 820
obra de 685
odio a 640
oficial de 653
oficina de 787
oh dios 3909
oh mi 656
oh no 3784
oh por 618
oh que 553
oh si 2842
oi que 647
oido hablar 1008
oido que 608
ojos de 717
ojos y 692
olvidate de 594
oportunidad de 1921
orden de 953
orgulloso de 867
otra cosa 2802
otra forma 590
otra manera 564
otra noche 541
otra parte 816
otra persona 1124
otra vez 10174
otras cosas 714
otro dia 1520
otro lado 2585
otro lugar 594
padre de 911
padre no 696
padre y 931
palabra de 586
papa no 689
par de 5284
para aca 559
para alla 1219
para comer 622
para el 12070
para ella 979
para ellos 810
para empezar 850
para encontrar 554
para eso 2143
para esta 855
para estar 940
para este 705
para esto 1101
para hablar 872
para hacer 2264
para ir 1116
para la 8027
para las 1623
para llegar 680
para los 3771
para mi 12023
para nada 1608
para no 1294
para nosotros 1757
para poder 1381
para que 18815
para quien 705
para salir 790
para salvar 571
para ser 2516
para siempre 2735
para su 1540
para tener 611
para ti 7574
para todos 1379
para tu 1117
para ud 662
para un 3079
para una 2304
para usted 1807
para ver 2173
para vivir 628
parece a 657
parece bien 829
parece muy 549
parece que 9648
parece ser 817
parece un 1611
parece una 1012
parte de 5554
parte del 1850
partir de 1154
pasa a 1086
pasa algo 933
pasa aqui 771
pasa con 1555
pasa nada 1878
pasa si 593
pasado por 600
pasar el 551
pasar por 1229
paso a 1335
paso con 1054
paso en 668
pedazo de 1163
pensaba que 1574
pensado en 798
pensado que 550
pensamos que 572
pensando en 2077
pensando que 744
pensar en 2210
pensar que 1956
pense en 741
pense que 7744
penso que 688
peor que 1083
perder el 799
perdida de 779
perdon por 594
permiso para 871
permitir que 545
pero a 1703
pero ahora 2267
pero al 771
pero antes 638
pero aun 1017
pero como 1639
pero con 913
pero creo 1636
pero cuando 1619
pero de 1022
pero debo 570
pero el 4783
pero ella 877
pero en 2305
pero era 581
pero es 5000
pero eso 2101
pero esta 2176
pero este 727
pero esto 940
pero estoy 1196
pero hay 1416
pero la 3229
pero las 686
pero le 971
pero lo 2884
pero los 1384
pero luego 547
pero me 3651
pero mi 931
pero no 25802
pero nunca 1801
pero para 737
pero por 2396
pero que 3888
pero quiero 733
pero se 2162
pero si 6864
pero solo 1214
pero son 547
pero su 816
pero tambien 743
pero te 1751
pero tenemos 637
pero tengo 1709
pero tiene 664
pero tienes 638
pero tu 2332
pero un 606
pero usted 716
pero ya 1907
pero yo 3926
persona que 1068
personas que 780
pesar de 1379
pidio que 957
pido que 549
piensa en 1473
piensa que 1785
piensan que 547
piensas que 1574
pienso en 1006
pienso que 2309
plan de 617
poco de 5957
poco mas 2857
poco tiempo 675
podemos hablar 900
podemos hacer 1587
podemos ir 796
poder de 899
podria estar 903
podria haber 1305
podria hacer 647
podria ser 3623
policia de 1092
por ahi 3264
por ahora 1253
por algo 870
por alla 577
por alli 924
por anos 745
por aqui 7832
por ciento 789
por cierto 1319
por dios 3108
por donde 1218
por ejemplo 1689
por el 19539
por ella 1515
por ello 810
por ellos 724
por encima 968
por esa 708
por ese 712
por eso 10783
por esta 904
por este 663
por esto 1363
por favor 37063
por fin 1834
por la 18971
por las 3133
por lo 7074
por los 3952
por mi 8501
por mucho 863
por nada 957
por no 989
por nosotros 894
por primera 1166
por que 75179
por ser 877
por si 2319
por su 4505
por supuesto 9421
por sus 1035
por telefono 1150
por ti 5461
por toda 818
por todas 1538
por todo 1629
por todos 1389
por tu 2879
por ultima 637
por un 7413
por una 3894
por usted 880
por venir 1089
porque el 1605
porque eres 632
porque es 1878
porque esta 685
porque la 998
porque lo 815
porque los 569
porque me 1718
porque no 5718
porque se 1034
porque si 1229
porque soy 712
porque te 1345
porque tu 851
porque yo 1249
posibilidad de 1004
posible que 1084
pregunto si 946
preocupes por 985
preparado para 667
presento a 836
presidente de 563
primer lugar 603
primera vez 3385
primero que 877
problema con 936
problema de 653
problema es 797
problemas con 795
problemas de 548
programa de 964
prometo que 657
proxima vez 1630
prueba de 873
pudo haber 577
pueda hacer 602
puede decir 612
puede estar 973
puede haber 737
puede hacer 2108
puede que 3580
puede ser 6448
puede ver 825
pueden ser 757
puedes decir 747
puedes hacer 1882
puedes hacerlo 874
puedes ir 777
puedes ser 579
puedes ver 793
puedo ayudar 687
puedo ayudarte 560
puedo creer 3490
puedo creerlo 1017
puedo decir 1603
puedo dejar 623
puedo esperar 593
puedo hablar 1399
puedo hacer 3933
puedo hacerlo 1427
puedo ir 1310
puedo quedarme 552
puedo ser 617
puedo ver 1583
puerta de 934
pues no 1508
pues si 831
pues yo 760
punto de 3033
que a 4316
que ahora 1737
que al 1044
que algo 915
que alguien 3689
que antes 579
que aqui 804
que asi 764
que aun 1286
que bien 2216
que bonito 631
que bueno 1390
que cada 580
que carajo 1082
que clase 2198
que como 701
que con 1000
que cono 1175
que conozco 643
que cosa 1055
que cree 935
que crees 2543
que creo 753
que cuando 1775
que de 1517
que debe 1092
que debemos 1099
que deberia 1448
que deberiamos 895
que deberias 679
que debes 942
que debia 688
que debo 2030
que decir 2642
que decirte 835
que demonios 2719
que dia 595
que diablos 3223
que dice 2887
que dicen 996
que dices 2974
que diga 837
que digo 1303
que dije 1118
que dijiste 1449
que dijo 2107
que dios 1537
que el 24548
que ella 3956
que ellos 1486
que en 3658
que encontrar 612
que era 7730
que eran 738
que eras 1362
que eres 5186
que es 42145
que esa 1289
que ese 1566
que eso 4520
que esos 565
que esperar 934
que esta 16951
que estaba 4600
que estaban 611
que estabas 1667
que estamos 3279
que estan 3908
que estar 2095
que estas 12737
que este 5005
que esten 601
que estes 1660
que esto 3841
que estoy 5939
que fue 4460
que fuera 1714
que fui 608
que ha 7407
que haber 1266
que habia 3100
que habla 717
que hablar 2212
que hablas 1884
que hable 654
que habria 588
que hace 4998
que hacemos 2243
que hacen 1890
que hacer 8651
que hacerlo 2219
que haces 8678
que hacia 835
que haga 2034
que hagas 889
que hago 1936
que han 1532
que haras 847
que hare 619
que haremos 796
que haria 843
que has 4213
que hay 10967
que haya 2768
que hayas 1211
que he 5552
que hemos 1433
que hice 1519
que hiciste 2039
que hizo 1916
que hora 1789
que hoy 654
que iba 2155
que ibas 605
que importa 1243
que io 548
que ir 4931
que irme 1810
que irnos 739
que jamas 931
que la 21599
que las 4783
que le 21594
que les 4532
que llegue 912
que lo 25254
que los 10835
que mas 3823
que mato 675
que me 41622
que mi 4036
que mierda 1386
que mis 840
que murio 646
que nada 1202
que nadie 3018
que necesita 824
que necesitamos 800
que necesitas 1111
que necesito 1138
que ni 899
que no 85937
que nos 11445
que nosotros 1412
que nunca 4829
que ocurre 2618
que ocurrio 1239
que opinas 832
que os 1472
que otra 680
que pagar 615
que para 853
que parece 1015
que pasa 13913
que pasara 802
que pase 1354
que paso 6875
que pena 586
que pensar 681
que pense 554
que piensa 915
que piensas 1899
que pienso 722
que podamos 1059
que podemos 1611
que podia 1131
que podria 2452
que podriamos 544
que por 1748
que pueda 3182
que puedas 1016
que puede 2850
que pueden 851
que puedes 2218
que puedo 4258
que que 1204
que queda 577
que queria 2218
que querias 1112
que quiera 1317
que quieras 2296
que quiere 5395
que quieren 1716
que quieres 9960
que quiero 4022
que quiza 685
que realmente 865
que sabe 1172
que sabemos 549
que saber 751
que sabes 1402
que salir 1266
que se 37225
que sea 8258
que sean 808
que seas 1038
que seguir 550
que sepa 602
que sepas 868
que ser 3548
que sera 1267
que seria 1583
que si 14541
que siempre 2037
que siento 649
que significa 3338
que solo 2901
que somos 1249
que son 3492
que soy 4559
que su 4175
que sucede 2940
que sucedio 1150
que sus 1211
que tal 8023
que tambien 741
que tan 1122
que te 44592
que tenemos 3516
que tener 1023
que tenga 1879
que tengas 1306
que tengo 5178
que tenia 2892
que tenias 846
que tiene 6127
que tienen 1583
que tienes 5065
que tipo 1200
que todavia 737
que todo 2994
que todos 2856
que trabajar 789
que tu 11064
que tus 597
que tuve 556
que ud 1569
que un 5492
que una 3242
que uno 1142
que usted 4158
que ustedes 886
que va 3438
que vamos 2118
que van 1025
que vas 3128
que vaya 1306
que vayas 709
que venga 1031
que venir 609
que veo 756
que ver 5083
que ves 587
que vi 834
que viene 1799
que vio 563
que volver 1064
que voy 3034
que vuelva 814
que ya 4445
que yo 12689
quedate aqui 963
queremos que 698
queria decir 583
queria que 1927
queria saber 556
quien era 1340
quien eres 2720
quien es 13191
quien esta 2121
quien fue 599
quien ha 908
quien habla 597
quien le 1967
quien lo 1852
quien mas 561
quien me 1148
quien no 953
quien quiere 695
quien sabe 1346
quien se 1818
quien soy 1514
quien te 2173
quien tiene 596
quien va 734
quienes son 1535
quiere decir 3356
quiere hablar 782
quiere que 3769
quiere saber 568
quiere ser 553
quiere un 622
quieren que 1221
quieres decir 4463
quieres hacer 882
quieres ir 1235
quieres que 5279
quieres saber 1094
quieres ser 721
quieres un 1209
quieres una 842
quieres ver 639
quiero a 1444
quiero decir 5228
quiero estar 916
quiero hablar 1946
quiero hacer 848
quiero ir 1287
quiero que 11809
quiero saber 1773
quiero ser 1533
quiero un 1020
quiero una 834
quiero ver 1387
quiero volver 652
quisiera que 549
quiza no 1568
quiza sea 796
quizas no 807
razon para 1006
razon por 1044
realidad no 1276
realmente no 1086
recuerdo que 722
refiero a 1012
regalo de 782
regresar a 974
regreso a 904
reina de 571
relacion con 632
respecto a 584
responsable de 723
resto de 2310
rey de 648
ropa interior 564
sabe como 802
sabe de 658
sabe donde 835
sabe lo 1713
sabe que 4336
sabemos que 1899
saben que 1587
saber como 713
saber lo 594
saber por 595
saber que 3452
saber quien 662
saber si 904
sabes a 854
sabes algo 548
sabes como 1658
sabes cuanto 558
sabes de 901
sabes donde 837
sabes lo 3732
sabes por 1007
sabes que 9618
sabes quien 814
sabia que 6839
sabias que 1135
sal de 1616
sala de 1541
salgamos de 822
salir a 746
salir con 806
salir de 3356
salvar a 764
san francisco 660
sangre de 799
se acaba 543
se acabo 4132
se acerca 1015
se caso 671
se como 2887
se convirtio 663
se cree 590
se da 733
se de 1714
se debe 710
se dice 973
se dirige 550
se donde 1190
se encuentra 1537
se es 768
se esta 4466
se estan 1182
se fue 3637
se fueron 832
se ha 9527
se habia 1281
se hace 1849
se han 2852
se hizo 834
se la 3055
se las 936
se le 4648
se les 1236
se llama 4251
se llamaba 1061
se llevaron 542
se llevo 794
se lo 16465
se los 1243
se me 5408
se mueva 912
se mueve 1025
se nada 1119
se necesita 594
se nos 1562
se parece 1009
se pero 1503
se pone 1119
se por 1965
se preocupe 2014
se puede 5229
se pueden 694
se puso 700
se que 17218
se queda 1025
se quedara 570
se quedo 752
se quien 1259
se refiere 876
se sabe 964
se si 2665
se sienta 633
se siente 2832
se supone 2910
se suponia 634
se te 3478
se trata 4558
se va 3932
se van 1381
se vaya 1289
se ve 2973
se ven 738
se volvio 787
se vuelve 702
sea el 1079
sea la 707
sea lo 840
sea que 1522
sea un 1172
sea una 819
segun el 577
segura de 1411
segura que 725
seguro de 3180
seguro que 6402
seis anos 573
seis meses 880
semana pasada 973
semana que 544
senal de 994
senor no 559
senoras y 588
sensacion de 646
sentido del 548
sepa que 612
sepas que 546
ser como 662
ser de 670
ser el 2588
ser humano 902
ser la 1529
ser mas 1148
ser mi 642
ser muy 943
ser que 1023
ser tan 1329
ser tu 927
ser un 4820
ser una 2596
sera el 1069
sera la 844
sera mejor 2717
sera un 1890
sera una 876
seria mejor 656
seria un 1132
seria una 855
serie de 630
servicio de 641
si a 1203
si algo 887
si alguien 1610
si alguna 590
si asi 1204
si bueno 1306
si claro 2315
si como 650
si creo 708
si de 995
si el 4545
si ella 895
si en 1155
si era 547
si eres 968
si es 8100
si ese 709
si eso 2506
si esta 2703
si estas 1125
si este 610
si esto 767
si estoy 1742
si estuviera 578
si fuera 2225
si fueras 637
si gracias 683
si hay 2184
si hubiera 1064
si la 4339
si las 957
si le 2912
si lo 11527
si los 1998
si me 8643
si mi 1008
si mismo 1276
si no 22838
si nos 2086
si o 558
si pero 5529
si por 2218
si pudiera 740
si puede 579
si puedes 861
si puedo 1364
si que 3781
si quiere 1778
si quieren 620
si quieres 4064
si quiero 817
si se 4874
si seguro 658
si senor 7331
si senora 830
si si 4445
si solo 950
si son 551
si soy 1081
si su 675
si te 6663
si tengo 945
si tiene 1147
si tienes 1583
si todo 724
si tu 2688
si tuviera 672
si un 1509
si una 627
si usted 1137
si vamos 773
si vas 611
si voy 554
si y 2250
si ya 1814
si yo 3229
sido muy 786
sido un 1942
sido una 1014
siempre es 728
siempre esta 604
siempre ha 593
siempre hay 649
siempre he 931
siempre lo 1194
siempre me 1732
siempre que 827
siempre se 785
siempre te 866
siento como 839
siento lo 656
siento mucho 2038
siento no 1135
siento pero 909
siento que 1503
significa eso 1096
significa que 2515
simplemente no 567
sin duda 1578
sin el 1000
sin embargo 2231
sin mi 1090
sin que 908
sin ti 828
sin un 566
sino que 569
siquiera se 701
sistema de 1220
sobre el 4856
sobre eso 710
sobre esto 614
sobre la 4005
sobre las 992
sobre lo 677
sobre los 1235
sobre mi 1709
sobre que 893
sobre su 957
sobre ti 969
sobre todo 1604
sobre tu 631
sobre un 770
sobre una 598
solo a 794
solo con 660
solo de 575
solo el 1192
solo en 1184
solo es 1803
solo esta 674
solo estaba 657
solo estoy 852
solo hay 1387
solo la 1112
solo le 618
solo lo 1154
solo los 730
solo me 1654
solo para 1997
solo por 1951
solo porque 1044
solo que 2682
solo queria 1961
solo quiero 2510
solo se 1665
solo soy 742
solo te 1200
solo tenemos 561
solo tengo 924
solo tienes 549
solo tu 549
solo un 4686
solo una 3391
somos amigos 558
somos los 814
son como 903
son de 1504
son la 594
son las 3574
son los 3389
son mas 891
son mis 835
son muy 1661
son para 698
son solo 581
son tan 991
son todos 619
son un 785
son una 782
son unos 753
soy de 1066
soy el 6133
soy la 2315
soy muy 914
soy su 1324
soy tan 780
soy tu 1782
soy un 7942
soy una 2794
soy yo 6010
sr lebowski 564
sr presidente 627
su alteza 654
su amigo 1021
su ayuda 774
su cabeza 898
su cara 771
su casa 2747
su corazon 685
su cuerpo 923
su dinero 962
su esposa 1997
su esposo 791
su familia 1206
su hermana 798
su hermano 1166
su hija 1457
su hijo 2311
su lado 645
su lugar 1002
su madre 2639
su majestad 1864
su mano 592
su marido 1239
su muerte 794
su mujer 1208
su nombre 3625
su padre 3451
su parte 648
su propia 1277
su propio 1267
su senoria 977
su tiempo 862
su trabajo 1844
su vida 3311
suena como 564
suerte de 947
suerte que 580
suficiente para 1391
sugiero que 725
supe que 910
supone que 2884
supongo que 8024
suponia que 648
supuesto que 1946
sus amigos 1105
sus armas 652
sus hijos 790
sus hombres 738
sus manos 803
sus ojos 1252
sus padres 1059
sus vidas 672
tal como 684
tal si 980
tal vez 13710
tambien es 1164
tambien lo 1248
tambien me 1291
tambien se 623
tambien te 1387
tambien tengo 554
tan bien 1335
tan bueno 701
tan dificil 544
tan facil 587
tan grande 670
tan lejos 809
tan mal 894
tan malo 604
tan pronto 1134
tan rapido 1076
tan solo 1226
tanto como 1262
tanto de 614
tanto que 1104
tanto tiempo 1084
tarde o 624
tarde para 722
tarjeta de 625
taza de 655
te acuerdas 2041
te amo 3342
te atreves 689
te conozco 978
te crees 808
te creo 773
te da 975
te dare 1552
te das 918
te dejare 617
te dejo 844
te diga 739
te digo 2121
te dije 3987
te dijo 1139
te dire 1879
te doy 955
te encuentras 709
te equivocas 858
te esta 1227
te estas 1472
te estoy 1528
te fue 580
te fuiste 619
te gusta 4501
te gustan 1053
te gustaria 1605
te gusto 610
te ha 3167
te habia 587
te hace 1425
te han 988
te hara 550
te has 3507
te he 4332
te hizo 582
te importa 2065
te juro 603
te la 1482
te llamare 900
te llamas 1678
te llamo 836
te llevare 731
te lo 12210
te matare 772
te mato 572
te metas 608
te molesta 790
te muevas 1536
te necesito 971
te odio 653
te parece 3993
te pasa 3010
te paso 571
te pido 579
te pongas 540
te preocupes 5920
te puedes 803
te puedo 1308
te quedas 886
te quedes 602
te quiere 577
te quiero 4869
te refieres 1587
te sientas 671
te sientes 2567
te tengo 1025
te toca 586
te traje 600
te va 2315
te vas 3339
te vayas 1876
te veo 1521
te vere 1213
te ves 2302
te vi 1199
te voy 3610
temo que 2731
ten cuidado 1864
tendra que 1393
tendran que 674
tendras que 1704
tendre que 1829
tendremos que 1451
tendria que 1285
tenemos a 966
tenemos el 754
tenemos la 665
tenemos mucho 687
tenemos que 9791
tenemos tiempo 540
tenemos un 3061
tenemos una 2087
tener a 604
tener la 594
tener que 2181
tener un 2233
tener una 1797
tenga que 677
tengas miedo 545
tengo a 1089
tengo algo 1349
tengo el 1613
tengo hambre 815
tengo idea 598
tengo la 1956
tengo miedo 1810
tengo mucho 762
tengo nada 1176
tengo que 18105
tengo tiempo 934
tengo un 5639
tengo una 6003
tenia anos 832
tenia el 559
tenia la 590
tenia miedo 588
tenia que 3136
tenia razon 979
tenia un 1694
tenia una 1371
tenias que 839
tenias razon 698
tenido que 679
tenido un 793
tenido una 579
ti mismo 906
ti no 595
ti que 544
ti tambien 567
ti te 666
ti y 1519
tiempo con 608
tiempo de 1986
tiempo en 925
tiempo para 3264
tiempo que 1971
tiempo y 914
tienda de 1017
tiene a 811
tiene algo 1022
tiene anos 566
tiene de 725
tiene derecho 616
tiene el 1841
tiene la 1808
tiene mas 737
tiene miedo 661
tiene nada 1425
tiene que 9644
tiene razon 2622
tiene sentido 1408
tiene su 747
tiene un 5321
tiene una 3856
tienen que 2322
tienen un 968
tienen una 779
tienes a 545
tienes algo 880
tienes el 1148
tienes idea 566
tienes la 1016
tienes miedo 1048
tienes que 12127
tienes razon 3451
tienes tu 561
tienes un 2773
tienes una 2260
tierra de 608
tipo de 5461
tipo es 652
tipo que 1511
toca a 685
toda esa 749
toda esta 927
toda la 8344
toda mi 1555
toda su 811
toda una 810
todas esas 774
todas formas 1198
todas las 7462
todas partes 1970
todavia esta 546
todavia no 3243
todo a 776
todo bien 2155
todo de 595
todo el 15721
todo en 1345
todo es 2008
todo eso 2437
todo esta 2804
todo este 1304
todo esto 5220
todo lo 12939
todo para 696
todo por 968
todo se 1350
todo sobre 598
todo un 1180
todo va 1057
todo y 617
todos a 891
todos en 842
todos esos 685
todos estan 751
todos estos 875
todos lados 1102
todos lo 897
todos los 12443
todos mis 632
todos modos 1818
todos nosotros 730
todos se 775
todos sus 586
todos ustedes 758
toma el 559
tomar el 927
tomar un 1107
tomar una 748
trabaja en 601
trabajando en 818
trabajar con 590
trabajar en 861
trabajo de 1310
trabajo en 1270
trabajo es 694
trabajo para 897
trabajo que 726
trabajo y 779
tras el 581
trata de 4456
trataba de 644
tratando de 3248
tratar de 961
trate de 1199
trato de 1630
traves de 2522
traves del 752
tres anos 924
tres cuatro 662
tres dias 1165
tres meses 581
tres semanas 689
tu amigo 1627
tu ayuda 945
tu cabeza 837
tu cara 621
tu casa 1752
tu corazon 855
tu crees 1074
tu cuerpo 570
tu culpa 752
tu dinero 752
tu eres 5882
tu esposa 1114
tu estas 1315
tu familia 1028
tu has 603
tu hermana 1104
tu hermano 1670
tu hija 540
tu hijo 1493
tu la 706
tu lo 2580
tu madre 4196
tu mama 1412
tu mano 609
tu me 2424
tu mismo 843
tu mujer 937
tu no 6713
tu nombre 1639
tu padre 4975
tu papa 1156
tu parte 816
tu problema 646
tu propio 586
tu puedes 869
tu que 1833
tu quieres 595
tu sabes 3243
tu solo 694
tu tambien 2625
tu te 1543
tu tienes 1255
tu trabajo 1201
tu vida 3153
tu y 5330
tus amigos 1234
tus cosas 553
tus hijos 570
tus manos 635
tus ojos 1015
tus padres 988
tuve que 1896
tuve un 757
tuve una 608
tuvo que 875
tuvo un 650
ud es 1135
ud no 1011
ud y 579
ultima vez 2875
ultimo que 601
un abogado 1064
un accidente 2095
un acuerdo 588
un agente 718
un amigo 2993
un animal 840
un ano 2412
un arbol 631
un arma 1652
un asesino 1352
un asunto 899
un ataque 1357
un auto 1251
un avion 1002
un banco 569
un bano 612
un bar 768
un barco 1049
un bebe 1182
un beso 1310
un buen 8807
un caballero 669
un caballo 706
un cafe 1122
un cambio 554
un campo 640
un carajo 559
un caso 1063
un chico 1989
un cigarrillo 711
un coche 1018
un consejo 574
un crimen 735
un cuarto 879
un cuchillo 622
un cuerpo 580
un desastre 749
un descanso 698
un dia 5823
un dios 824
un doctor 608
un equipo 954
un error 2249
un fantasma 600
un favor 2071
un gato 674
un genio 827
un golpe 800
un gran 5792
un grupo 1231
un hermano 573
un heroe 828
un hijo 1841
un hombre 14266
un honor 763
un hotel 578
un idiota 1447
un imbecil 569
un informe 640
un joven 775
un juego 1804
un lado 1317
un ladron 800
un largo 734
un libro 1202
un loco 748
un lugar 3865
un mal 1347
un maldito 1042
un medico 937
un mensaje 1795
un mes 1569
un milagro 754
un millon 2508
un minuto 5664
un modo 569
un momento 10608
un monstruo 793
un monton 2263
un mundo 1270
un nino 3276
un nombre 1272
un nuevo 2323
un numero 777
un oficial 731
un ojo 631
un padre 694
un par 5297
un paseo 974
un paso 705
un pedazo 600
un pequeno 2316
un perro 1693
un placer 2183
un plan 1225
un poco 22006
un policia 1077
un poquito 917
un problema 3218
un programa 705
un punto 918
un puto 597
un rato 2006
un regalo 1617
un secreto 792
un segundo 3237
un ser 891
un sistema 627
un sitio 1077
un soldado 664
un solo 1560
un sueno 1635
un tal 630
un taxi 1094
un telefono 551
un tiempo 2139
un tio 691
un tipo 4101
un tiro 708
un tonto 617
un trabajo 2734
un trago 1663
un traje 608
un trato 1171
un tren 634
un vaso 693
un verdadero 1021
un viaje 1172
un viejo 1362
un vistazo 1643
una amiga 786
una bolsa 945
una bomba 830
una botella 798
una broma 1768
una buena 5208
una caja 962
una cancion 892
una carta 1201
una casa 1661
una cena 603
una cerveza 887
una chica 3942
una cita 2003
una ciudad 639
una copa 1396
una cosa 6005
una de 4790
una decision 674
una emergencia 579
una especie 1629
una estrella 837
una explicacion 634
una familia 1104
una fiesta 1913
una forma 1419
una foto 1406
una gran 4514
una guerra 961
una habitacion 652
una hija 629
una historia 1615
una hora 3165
una idea 2222
una llamada 1421
una locura 1559
una madre 578
una mala 873
una maldita 626
una manera 1120
una mano 1389
una maquina 767
una mentira 554
una mierda 1601
una mision 675
una mujer 6908
una nave 1359
una nina 1512
una noche 2155
una nota 620
una nueva 1770
una obra 839
una oportunidad 1495
una orden 1430
una palabra 1723
una paliza 615
una pareja 568
una parte 773
una pelea 675
una pelicula 1184
una pena 649
una pequena 1575
una persona 2459
una pesadilla 821
una pistola 965
una pregunta 2260
una prueba 836
una puta 917
una razon 986
una relacion 883
una respuesta 685
una reunion 984
una semana 2582
una senal 856
una situacion 814
una sola 1631
una sorpresa 857
una taza 607
una tienda 663
una trampa 1288
una vez 9503
una vida 2049
una vieja 684
una vuelta 873
una y 894
unas horas 545
unico que 4866
uno a 549
uno de 9420
uno dos 1459
uno en 714
uno no 593
uno para 566
uno por 571
uno que 709
uno se 639
unos anos 659
unos cuantos 544
unos dias 1115
unos minutos 991
unos pocos 555
usar el 589
usted es 2739
usted esta 938
usted lo 862
usted me 880
usted no 2783
usted que 705
usted sabe 895
usted se 722
usted tiene 570
usted y 1107
ustedes dos 931
ustedes no 555
va a 24960
va bien 887
va en 707
va todo 745
vais a 600
vale la 870
vale que 941
vamonos de 666
vamos a 21821
vamos al 889
vamos no 573
vamos por 775
vamos vamos 2246
van a 8185
vas a 17996
vaso de 554
vaya a 1738
vayamos a 702
vayan a 735
vayas a 717
ve a 3377
ve por 703
veces me 630
vemos en 661
ven a 1842
ven aca 1467
ven aqui 4302
ven conmigo 1115
venga a 819
vengo a 665
venido a 2039
venir a 1795
venir aqui 749
veo a 772
veo que 2079
ver a 5209
ver al 1018
ver como 1366
ver con 2466
ver el 1703
ver esto 637
ver la 1395
ver las 604
ver lo 773
ver que 2051
ver si 2830
verdad es 1608
verdad no 865
verdad que 1286
ves a 640
ves que 662
vete a 2492
vete al 1222
vete de 757
vez de 1623
vez el 579
vez en 2682
vez lo 716
vez mas 1751
vez me 808
vez no 2184
vez por 570
vez que 6640
vez se 549
vez sea 636
vez te 689
vez y 569
vi a 1295
vi en 704
vida a 700
vida de 2086
vida en 1257
vida es 1308
vida no 726
vida por 542
vida que 716
vida y 1455
viejo amigo 709
viene a 884
viene de 607
viene el 584
vienes a 614
vine a 1510
vino a 1179
visto a 2261
visto en 777
vive en 977
vivir con 790
vivir en 820
volvamos a 707
volver a 5704
volver al 621
volvera a 1136
volveras a 547
volvere a 1516
volveremos a 619
volvi a 600
volvio a 864
voy a 37907
voy al 684
voy para 635
voy por 665
voz de 558
vuelta a 939
vuelto a 1064
vuelva a 1465
vuelvas a 866
vuelve a 1873
vuelves a 585
vuelvo a 700
y a 10002
y ademas 850
y ahi 558
y ahora 7254
y al 2206
y aqui 1426
y asi 1722
y aun 997
y bi 2108
y bien 1267
y caballeros 1358
y como 3408
y con 2565
y creo 1138
y cuando 3623
y de 5368
y del 893
y despues 2246
y dijo 573
y donde 1002
y dos 911
y el 17919
y ella 1982
y ellos 731
y en 4764
y entonces 2379
y es 3363
y esa 1072
y ese 1340
y eso 3896
y esta 2711
y estas 642
y este 1436
y esto 1344
y estoy 1308
y fue 708
y ha 614
y hay 852
y he 803
y la 15226
y las 3980
y le 4539
y les 1048
y lo 8016
y los 7987
y luego 5927
y mas 1552
y me 10131
y medio 1043
y mi 3415
y mis 708
y muy 697
y nada 878
y nadie 851
y ni 698
y no 20824
y nos 3044
y nosotros 880
y nunca 1525
y otra 1240
y para 2263
y por 5376
y que 15211
y quien 1398
y quiero 1186
y sabes 787
y se 8699
y si 8988
y siempre 858
y sin 1331
y solo 1311
y su 4511
y sus 1961
y tambien 1703
y te 6735
y tengo 1116
y tiene 842
y todo 2879
y todos 1351
y tu 12585
y tus 750
y ud 724
y un 5411
y una 3967
y usted 1928
y ver 627
y voy 574
y y 559
y ya 2449
y yo 18247
ya basta 1480
ya casi 927
ya era 619
ya es 1983
ya esta 4574
ya estamos 740
ya estan 601
ya estas 598
ya estoy 1179
ya ha 1088
ya he 1201
ya hemos 635
ya la 800
ya le 1024
ya lo 7909
ya me 3136
ya no 11889
ya nos 802
ya que 2426
ya sabe 1148
ya saben 573
ya sabes 5096
ya se 5445
ya te 2688
ya tengo 804
ya veo 2346
ya veras 609
ya voy 1462
yo a 751
yo creo 1821
yo digo 712
yo diria 691
yo el 658
yo en 615
yo era 1590
yo estaba 2047
yo estoy 1790
yo fui 639
yo he 976
yo ire 575
yo la 1653
yo le 2161
yo lo 4862
yo los 715
yo me 5347
yo mismo 1378
yo no 18367
yo nos 716
yo nunca 1246
yo podria 557
yo puedo 1176
yo que 1166
yo queria 727
yo quiero 1525
yo se 2980
yo si 1470
yo siempre 684
yo solo 2653
yo soy 6815
yo tambien 7233
yo tampoco 1574
yo te 4261
yo tengo 2260
yo tenia 1029
yo voy 1378
yo y 1118
yo ya 1061
yo yo 671
you re 670
zona de 629
"""

    // The English seed (v0.55i, LABLOG entry #22):
    // top 5.000 pairs of the lab's English bigram
    // table, same compact format as the Spanish seed.
    private static let seedENRaw = """
a a 1030
a baby 2071
a bad 3888
a bag 697
a beautiful 1924
a beer 758
a better 2164
a big 7428
a bird 719
a bit 7045
a bitch 3541
a black 884
a book 973
a bottle 818
a boy 1737
a break 1727
a bunch 1737
a call 1608
a car 2250
a case 790
a certain 1050
a chance 4047
a child 2323
a choice 887
a cigarette 702
a cold 761
a complete 725
a cop 1648
a couple 6067
a crime 926
a cup 1342
a damn 974
a date 1408
a day 2893
a dead 1580
a deal 1957
a different 1398
a doctor 3019
a dog 1429
a dozen 698
a dream 1434
a drink 3441
a family 1312
a father 876
a favor 1441
a few 10983
a fight 1286
a fine 1479
a fire 845
a first 758
a fool 1526
a friend 3970
a fuckin 718
a fucking 3313
a full 1177
a game 1794
a gift 1070
a girl 4060
a glass 790
a good 17101
a great 6919
a gun 2287
a guy 3646
a half 2280
a hand 1727
a hard 989
a heart 1273
a hell 777
a hero 968
a high 730
a hole 940
a horse 777
a hot 990
a house 962
a huge 721
a human 1043
a hundred 1506
a hurry 861
a job 3077
a joke 1530
a kid 1865
a killer 710
a kind 779
a kiss 746
a knife 780
a lady 1041
a lawyer 1021
a letter 1211
a lie 1070
a life 1277
a little 29798
a living 1053
a long 6919
a look 3894
a lot 18649
a lovely 1046
a man 12741
a matter 2152
a meeting 776
a member 737
a mess 825
a message 1630
a million 1998
a minute 11117
a miracle 775
a mistake 1853
a moment 3227
a month 1862
a mother 947
a movie 891
a name 1392
a new 6816
a nice 4516
a night 850
a number 733
a one 726
a pair 1062
a part 1054
a party 1623
a perfect 893
a person 1202
a personal 736
a phone 1236
a picture 1316
a piece 1945
a place 2839
a plan 901
a plane 945
a pleasure 912
a point 890
a pretty 1768
a private 853
a problem 3907
a question 2163
a real 4725
a really 1357
a reason 1079
a ride 1172
a right 873
a rock 695
a room 782
a seat 1213
a second 5203
a secret 1300
a shame 786
a ship 877
a shit 1309
a shot 1101
a simple 767
a single 1406
a small 2373
a soldier 778
a son 945
a song 719
a special 1169
a story 1053
a strange 810
a stranger 722
a sudden 870
a surprise 970
a team 775
a terrible 1147
a thing 3597
a thousand 1640
a time 2625
a vampire 718
a very 7080
a walk 838
a war 948
a way 3340
a week 3020
a while 4614
a whole 2232
a wife 895
a woman 5782
a wonderful 1477
a word 2689
a world 928
a year 3235
a young 1396
ability to 769
able to 6499
about a 4658
about all 751
about her 1741
about him 1738
about his 1204
about how 916
about it 13944
about me 3926
about my 2765
about our 862
about that 6845
about the 14038
about them 780
about this 6794
about time 828
about to 4016
about us 1043
about what 3034
about you 7675
about your 3969
according to 2017
across the 2356
act like 921
actually i 1554
admit it 766
afraid i 1025
afraid of 2859
afraid to 896
after a 1208
after all 3341
after i 1076
after me 946
after that 1431
after the 3681
after you 2022
again and 752
again i 759
against the 2233
agent mulder 737
agree with 896
ahead of 833
air force 721
all a 904
all about 3008
all alone 933
all around 764
all be 1032
all day 2479
all for 994
all have 745
all he 822
all his 884
all i 6757
all in 1753
all it 694
all know 873
all my 3023
all night 2191
all of 8758
all our 803
all over 4991
all right 58061
all that 5464
all the 21459
all these 2484
all this 5989
all those 2217
all to 765
all we 2164
all you 4055
all your 2302
allow me 821
allowed to 1039
alone in 877
along the 826
along with 1315
always be 1035
always been 1281
always have 735
always the 758
always wanted 926
am a 2011
am going 745
am i 11228
am not 3305
am so 1009
am sorry 974
am the 1587
an accident 1309
an emergency 891
an eye 1121
an hour 3995
an idea 1436
an idiot 1499
an officer 788
an old 2945
an order 903
and a 11649
and after 788
and all 3829
and an 702
and and 1212
and as 1414
and be 1368
and bring 877
and by 749
and come 890
and do 1679
and don 2189
and even 866
and every 753
and everything 1506
and find 1009
and for 2002
and gentlemen 2056
and get 5882
and give 1143
and go 2031
and good 760
and have 1989
and he 11467
and her 1523
and here 1455
and his 3477
and how 2242
and i 54850
and if 5457
and in 2708
and is 827
and it 9954
and just 1260
and keep 981
and leave 916
and let 2067
and look 1164
and make 1613
and maybe 753
and me 3696
and more 832
and my 4219
and no 1896
and not 2455
and now 5433
and of 892
and on 925
and one 1240
and our 1007
and out 1042
and put 1093
and say 1158
and see 2699
and she 5008
and so 3532
and some 1109
and take 1987
and talk 840
and tell 2034
and that 9708
and the 24877
and then 12546
and there 3995
and they 7261
and this 4767
and those 761
and to 2430
and two 738
and uh 2273
and watch 782
and we 11001
and what 5667
and when 3250
and where 1115
and who 1601
and why 1121
and with 1154
and yet 990
and you 27835
and your 5163
another one 1861
answer me 765
answer the 737
answer to 788
any idea 1021
any more 3934
any of 3069
any other 1674
any time 1029
any way 941
anybody else 804
anyone else 1200
anyone who 732
anything about 2278
anything else 1993
anything i 1198
anything like 904
anything that 713
anything to 2715
anything you 1605
anyway i 935
appreciate it 773
are a 4201
are all 1999
are at 788
are coming 792
are going 2728
are gonna 1567
are good 695
are here 1208
are in 2472
are just 1005
are my 1705
are no 1463
are not 4727
are now 900
are on 944
are out 717
are so 2161
are still 1181
are the 7202
are there 1070
are these 1194
are they 4686
are those 948
are to 986
are too 852
are very 1091
are we 8833
are you 89010
are your 1371
around and 1133
around here 3496
around the 3644
around with 871
around you 712
as a 11450
as an 1373
as far 1834
as for 885
as good 1125
as he 1715
as i 7887
as if 3030
as it 3118
as long 3206
as much 2339
as my 834
as possible 1011
as she 865
as soon 3204
as the 4860
as they 1778
as to 947
as we 2853
as well 4932
as you 8081
as your 1268
ask for 1595
ask her 860
ask him 1447
ask me 2061
ask the 841
ask you 5100
asked for 1283
asked me 2121
asked you 1398
asking for 698
asking me 777
asking you 1030
at a 4437
at all 8123
at any 811
at first 1263
at her 1342
at him 1458
at his 1221
at home 2649
at it 2601
at last 1064
at least 7226
at me 6007
at my 2595
at night 1686
at once 1854
at that 4164
at the 30555
at this 6296
at us 1094
at work 703
at you 3463
at your 2764
aware of 864
away and 772
away from 6579
away with 1495
back and 2232
back at 1160
back for 949
back from 1054
back here 2223
back home 987
back in 4889
back into 899
back of 1240
back on 2263
back the 901
back there 1555
back to 13985
back up 1391
back with 959
bad for 724
bad news 983
based on 745
be a 19615
be able 4078
be afraid 1360
be all 2932
be alone 931
be an 2036
be at 1228
be back 3467
be better 1041
be careful 2480
be dead 1201
be doing 803
be done 1340
be fine 2297
be going 932
be good 1583
be great 817
be happy 1889
be here 4745
be home 730
be honest 889
be in 5346
be it 720
be just 807
be late 1055
be like 1763
be more 1624
be my 2136
be nice 1194
be no 1467
be ok 743
be okay 1168
be on 2155
be one 967
be out 1409
be over 735
be quiet 946
be ready 1011
be right 3438
be so 2975
be some 794
be something 740
be sure 1135
be that 1182
be the 8724
be there 2998
be too 1236
be true 886
be very 1854
be with 2653
be your 2189
beat it 827
beat the 705
because he 2850
because i 9212
because if 923
because it 2695
because of 4125
because she 1193
because the 1501
because they 1732
because we 1943
because you 5683
become a 1611
been a 4422
been able 726
been doing 817
been here 1369
been in 2513
been looking 1111
been on 940
been so 897
been there 1167
been thinking 1056
been through 730
been to 1235
been trying 734
been waiting 937
been working 720
before he 1371
before i 2983
before it 1011
before that 703
before the 3320
before they 1228
before we 2136
before you 3502
beg your 887
began to 786
beginning to 856
behind the 1568
behind you 995
being a 2024
believe i 1106
believe in 2172
believe it 3733
believe me 3137
believe that 2918
believe this 1571
believe you 2712
belong to 759
belongs to 1001
best friend 1628
best of 789
bet you 1528
better be 1022
better get 1470
better go 1070
better than 4137
better to 732
between the 1172
between us 1016
between you 930
big deal 1220
bit more 726
bit of 2911
both of 2082
bother you 954
bottle of 708
bottom of 765
break it 853
bring her 797
bring him 1246
bring it 1560
bring me 1084
bring the 1078
bring you 1142
broke up 719
brought you 1183
bunch of 2192
but a 2012
but as 931
but at 718
but don 1697
but for 1038
but he 7776
but how 1339
but i 37477
but if 4547
but in 1534
but it 12531
but let 857
but my 1730
but no 1425
but not 2988
but now 2154
but one 866
but she 2925
but that 4560
but the 7245
but then 1919
but there 3393
but they 4293
but this 3100
but to 1149
but uh 1145
but we 7252
but what 3471
but when 1576
but who 714
but why 1569
but with 732
but you 17640
but your 905
buy a 992
buy you 957
by a 3487
by my 1077
by now 1276
by one 709
by that 839
by the 13258
by this 704
by your 979
bye bye 1238
call a 821
call for 978
call her 923
call him 1506
call it 2490
call me 4500
call the 2869
call you 3276
called me 1105
called the 1223
calm down 2665
came back 1418
came from 1128
came here 1562
came home 728
came in 1308
came out 790
came to 3635
came up 859
can be 5781
can come 1047
can do 9176
can feel 761
can find 1348
can get 5488
can give 846
can go 2918
can handle 1223
can have 1849
can hear 1108
can help 1925
can i 13917
can just 874
can keep 889
can make 2297
can never 789
can not 1033
can only 1152
can say 1162
can see 4976
can still 1115
can take 2335
can talk 1270
can tell 2770
can use 876
can we 4545
can you 14272
cannot be 828
car and 745
care about 1955
care for 844
care of 7703
care to 824
care what 799
carry on 878
case i 694
cause i 2912
cause you 1326
chance of 776
chance to 2520
change the 1014
change your 806
charge of 927
check it 1318
check out 877
check the 1107
clears throat 929
close the 948
close to 1767
close your 703
come along 1388
come and 2585
come back 7434
come down 1384
come for 704
come from 2054
come here 8219
come home 1465
come in 7680
come on 59190
come out 2991
come over 1579
come to 7882
come up 2284
come with 3455
come you 865
comes to 1432
coming back 1630
coming from 960
coming in 1448
coming out 801
coming to 1748
coming up 1296
contact with 866
could be 7963
could do 2415
could get 1748
could go 1136
could have 4424
could help 813
could i 2463
could just 1010
could make 947
could never 771
could not 1044
could see 864
could take 953
could use 1722
could ve 1950
could we 757
could you 5389
count on 755
couple of 5122
course i 2737
course it 883
course not 1544
course you 1673
cup of 1422
cut it 1152
cut off 904
cut the 895
da da 1047
damn it 3302
dance with 733
dare you 1224
day and 1147
day i 1583
day in 730
day of 1341
day you 952
days ago 720
deal with 2424
dealing with 867
decided to 2166
depends on 853
did a 1054
did he 5189
did i 5370
did it 5901
did not 3736
did she 1849
did that 1545
did the 1924
did they 1802
did this 1339
did to 772
did we 892
did you 35360
died in 782
do a 2481
do about 1062
do anything 3652
do as 888
do for 2312
do have 1136
do i 9401
do is 3066
do it 20155
do know 899
do me 1582
do my 850
do not 10038
do now 1361
do something 3812
do that 11079
do the 4078
do they 2257
do this 7110
do to 2248
do we 6653
do what 3144
do whatever 854
do with 6569
do you 84786
do your 1004
does he 3064
does it 4366
does not 2930
does she 1195
does that 3387
does the 1207
does this 1459
doing a 845
doing here 4806
doing in 1114
doing it 1378
doing the 821
doing this 2112
done it 1335
done that 734
done to 1184
done with 1040
door opens 854
down a 930
down and 2540
down at 772
down for 741
down here 3686
down in 1745
down on 1461
down the 4354
down there 3210
down to 3995
down with 857
drop the 928
during the 2048
each other 6604
easy to 1092
else is 746
else to 763
end of 3941
end up 1634
enough for 1709
enough of 1009
enough to 4376
even a 1362
even have 760
even if 3350
even know 2512
even more 856
even the 1532
even though 1077
ever been 1021
ever had 954
ever heard 764
ever see 765
ever seen 1387
ever since 1605
every day 3114
every night 1118
every time 2481
everything i 1597
everything is 1364
everything that 1004
everything you 1436
exactly the 757
exactly what 1964
except for 849
excuse me 13170
eye on 1184
eyes and 738
fact i 1076
fact that 1476
fall in 1019
far as 1693
far away 985
father and 998
father is 848
father was 1234
feel better 1384
feel it 1214
feel like 3523
feel so 756
feel that 970
feel the 1126
felt like 807
few days 1509
few hours 739
few minutes 1134
figure it 848
figure out 1440
find a 3500
find her 1032
find him 1982
find it 2460
find me 1025
find out 5263
find that 917
find the 2752
find them 1042
find you 1518
find your 772
first day 734
first i 865
first of 940
first place 772
first thing 928
first time 3413
five minutes 1728
five years 1216
fix it 926
follow me 1373
follow the 715
for a 28670
for all 3068
for an 2443
for another 855
for anything 754
for being 805
for coming 1036
for dinner 1102
for everything 729
for example 713
for god 1161
for her 3228
for him 4768
for his 2200
for hours 833
for it 5798
for me 17607
for my 4820
for myself 774
for nothing 966
for now 1072
for one 2650
for our 1760
for some 1796
for someone 824
for something 828
for sure 1155
for that 4986
for the 35062
for their 862
for them 1892
for this 6253
for those 823
for three 948
for two 1564
for us 4222
for what 3266
for years 2970
for you 27589
for your 7241
for yourself 1378
forced to 741
forget about 1726
forget it 2599
forget the 980
forgive me 2558
forgive you 710
forgot to 755
forward to 945
found a 1498
found him 973
found in 847
found it 1234
found out 1552
found the 1476
four years 840
free to 972
friend of 1895
from a 3727
from her 909
from here 2263
from him 810
from his 1081
from me 4116
from my 2422
from now 1912
from that 1330
from the 20301
from this 1427
from us 695
from what 778
from you 2702
from your 1913
front of 3328
fuck are 1938
fuck is 1428
fuck it 972
fuck me 737
fuck off 944
fuck out 807
fuck up 1355
fuck you 4363
fucked up 1087
full of 3337
gave him 939
gave it 914
gave me 2483
gave you 1507
get a 10373
get all 781
get away 3124
get back 5751
get down 2491
get em 1030
get going 1068
get her 2065
get here 967
get him 4844
get his 818
get home 946
get in 6178
get into 1575
get it 9118
get lost 951
get married 1962
get me 4679
get my 2282
get off 3727
get on 2243
get one 736
get out 14272
get outta 1565
get over 1409
get ready 1134
get rid 2271
get some 3724
get started 752
get that 3495
get the 11972
get them 2488
get there 1935
get this 3420
get those 996
get through 1039
get to 6621
get up 4359
get us 1542
get you 5534
get your 4878
getting a 1284
getting married 1326
getting out 811
getting the 760
give a 2041
give her 1255
give him 3172
give it 4937
give me 16103
give the 1405
give them 1192
give up 2328
give us 2593
give you 8292
giving me 715
glad to 1630
glad you 2125
go after 695
go ahead 5099
go and 2898
go around 772
go away 3195
go back 6182
go down 1528
go for 2038
go get 2501
go go 2730
go home 5071
go in 3231
go into 1088
go now 1696
go of 1138
go on 9047
go out 3873
go over 1037
go see 786
go there 1224
go through 1478
go to 16033
go up 1366
go with 2866
goa uld 1849
god bless 697
god damn 943
god i 1744
god you 792
goddamn it 1823
goes on 729
goes to 1024
goin on 903
going anywhere 751
going back 1536
going down 1099
going home 1098
going in 989
going on 10137
going out 1862
going through 833
going to 43554
going with 726
gone to 898
gonna be 10398
gonna blow 814
gonna die 874
gonna do 4635
gonna find 793
gonna get 3929
gonna give 1056
gonna go 2827
gonna happen 767
gonna have 4096
gonna kill 1905
gonna let 902
gonna make 1829
gonna need 1287
gonna put 740
gonna say 698
gonna take 2112
gonna tell 1209
good afternoon 796
good as 894
good at 1559
good boy 785
good bye 2676
good day 1384
good enough 1196
good evening 2420
good for 2960
good idea 2376
good job 1378
good looking 718
good luck 3411
good man 1100
good morning 4514
good news 1202
good night 6663
good one 995
good thing 1227
good time 1512
good to 3350
good work 711
got a 21198
got all 901
got an 1704
got any 1379
got her 723
got here 1339
got him 2170
got in 1063
got into 794
got it 8034
got me 1570
got my 1479
got no 1701
got nothing 1071
got one 1281
got out 997
got some 2324
got something 1559
got that 1961
got the 7322
got there 710
got this 1454
got to 15833
got two 1079
got you 1854
got your 1859
gotta be 1658
gotta do 1210
gotta get 2353
gotta go 2775
grew up 791
grow up 770
guess i 2850
guess it 922
guess that 936
guess we 906
guess what 1058
guess you 1519
gun down 730
guy in 740
guy is 766
guy that 741
guy who 1769
guys are 1808
ha ha 5608
had a 12382
had an 1299
had been 2386
had enough 863
had it 1458
had my 771
had no 2335
had some 950
had the 3032
had this 899
had to 9460
half a 1605
half an 910
half of 850
half the 871
handle it 1064
handle this 832
hands off 758
hang on 2164
hang out 794
happen to 2535
happened to 5549
happens to 1327
happy birthday 999
happy to 1468
hard to 3121
has a 5169
has been 6920
has come 1249
has got 813
has he 727
has it 903
has no 1594
has nothing 726
has the 1909
has to 4450
hate to 1504
hate you 772
have a 36334
have all 1064
have an 3368
have another 936
have any 4739
have anything 1395
have been 11757
have come 1258
have done 2563
have enough 835
have fun 1239
have gone 840
have got 1352
have had 1443
have i 1981
have it 4135
have just 788
have known 733
have left 890
have made 1061
have much 823
have my 2068
have never 1157
have no 7247
have not 1386
have nothing 1074
have one 2299
have seen 1342
have some 3566
have something 1646
have taken 790
have that 1813
have the 8861
have them 971
have this 1704
have time 1856
have to 48653
have two 921
have we 1166
have you 18279
have your 2580
having a 2901
he always 792
he asked 893
he came 1507
he can 5956
he comes 1146
he could 3423
he couldn 1099
he did 3693
he didn 4952
he died 1472
he do 811
he does 1999
he doesn 4702
he doing 990
he gave 948
he gets 1501
he go 823
he goes 982
he got 2841
he had 4996
he has 5989
he hasn 914
he is 11132
he isn 725
he just 2706
he knew 1143
he knows 2528
he left 963
he likes 886
he ll 9502
he looks 1244
he loves 830
he made 893
he may 1037
he might 1184
he must 1682
he needs 1212
he never 1474
he really 721
he said 5958
he saw 804
he say 1471
he says 2942
he should 1107
he still 918
he thinks 1359
he told 1900
he took 1166
he used 1071
he wanted 1680
he wants 3890
he was 22529
he wasn 1306
he went 1677
he will 2781
he won 2296
he would 2430
he wouldn 914
head of 804
hear about 774
hear it 1564
hear me 3386
hear that 2193
hear the 1344
hear what 1053
hear you 2290
heard a 738
heard about 1030
heard it 812
heard of 2063
heard that 1213
heard the 1500
heard you 1267
heart attack 799
hell are 2108
hell do 850
hell is 2861
hell of 1209
hell out 889
help him 1005
help it 722
help me 7253
help us 1982
help you 6933
her a 1325
her and 1515
her back 1243
her father 802
her for 837
her go 1014
her husband 1101
her i 848
her in 1682
her life 964
her mother 815
her name 1386
her out 1131
her own 945
her that 722
her the 779
her to 3298
her up 1283
here a 832
here all 959
here and 5170
here are 777
here at 1354
here before 716
here but 777
here comes 1033
here for 3397
here he 937
here i 2791
here in 3482
here is 2631
here it 1631
here now 1297
here on 1458
here they 736
here to 6112
here today 772
here tonight 871
here we 4489
here with 1997
here you 4211
hey come 760
hey guys 1004
hey hey 3180
hey how 769
hey i 2096
hey it 703
hey look 886
hey man 1228
hey that 763
hey wait 815
hey what 1825
hey you 3586
high school 1774
him a 3091
him alone 706
him and 2799
him at 885
him back 1180
him but 944
him down 1168
him for 1830
him go 1077
him he 1001
him i 1626
him in 3962
him now 707
him off 936
him on 1462
him out 3473
him that 1482
him the 1848
him to 6411
him up 2296
him with 1313
him you 917
his eyes 957
his face 1065
his father 1934
his hands 718
his head 1620
his life 1762
his mind 737
his mother 1059
his name 3456
his own 3168
his way 1161
his wife 2193
history of 883
hit him 712
hit me 1143
hit the 1830
hold it 2705
hold of 755
hold on 5170
hold the 731
hold your 853
home and 1527
home to 868
home with 754
honey i 798
hong kong 962
hope so 1003
hope that 969
hope you 3297
house and 829
how about 6273
how are 6695
how can 5268
how come 2110
how could 3128
how dare 1132
how did 5414
how do 10304
how does 1500
how far 865
how he 1227
how i 2977
how is 2298
how it 2375
how long 4986
how many 5104
how much 7528
how old 945
how the 1805
how they 1075
how to 6153
how was 1361
how we 1402
how will 801
how would 1329
how you 7636
human being 804
hurry up 3052
hurt me 820
hurt you 1649
i agree 984
i ain 3035
i almost 874
i already 1227
i also 915
i always 3222
i am 34010
i appreciate 1178
i are 1284
i ask 2847
i asked 2082
i assume 725
i be 1245
i beg 1649
i believe 4216
i bet 2438
i better 733
i bought 1102
i brought 1661
i call 1989
i called 1560
i came 4430
i can 62810
i cannot 2647
i care 928
i come 2640
i could 14799
i couldn 5713
i decided 753
i did 10398
i didn 22727
i do 18869
i don 95387
i doubt 907
i even 794
i ever 2404
i feel 7137
i fell 713
i felt 1797
i figure 760
i figured 1375
i find 2122
i forgot 1752
i found 4110
i gave 2108
i get 9195
i give 2281
i go 3783
i going 699
i gonna 760
i got 24154
i gotta 4980
i guess 11250
i had 15462
i hadn 811
i hate 4670
i have 46133
i haven 6198
i hear 2575
i heard 5067
i help 1882
i hope 7692
i i 3634
i ii 1815
i just 23063
i keep 1171
i kept 744
i killed 1144
i knew 7116
i know 48402
i learned 708
i leave 877
i left 1993
i let 1048
i like 7776
i liked 733
i live 1316
i ll 93584
i look 2181
i looked 792
i lost 1695
i love 13027
i loved 1134
i made 3135
i make 1658
i may 2681
i mean 25424
i meant 1233
i met 1892
i might 3150
i miss 1403
i missed 1081
i must 6288
i need 15685
i needed 877
i never 9072
i only 2332
i owe 1397
i promise 2716
i promised 827
i put 2123
i ran 906
i read 1454
i really 5867
i remember 3460
i said 10895
i saw 7417
i say 6862
i see 11703
i sent 843
i shall 2273
i should 7785
i shouldn 1246
i speak 939
i spent 952
i started 970
i still 3016
i suggest 1180
i suppose 3504
i supposed 998
i swear 3181
i take 2574
i talk 1166
i tell 4815
i think 37898
i thought 18492
i told 10136
i took 2515
i tried 2094
i trust 937
i try 857
i uh 1342
i understand 5191
i used 2486
i ve 58856
i wanna 4683
i want 31989
i wanted 6721
i was 50362
i wasn 3682
i went 3898
i were 2282
i will 16527
i wish 5062
i won 9234
i wonder 2710
i work 1425
i would 11070
i wouldn 5522
i wrote 703
idea of 1237
idea what 1054
if a 927
if anything 770
if he 9071
if i 26536
if it 9907
if my 814
if not 832
if only 968
if she 3741
if that 2656
if the 4572
if there 3178
if they 5580
if this 1874
if we 11176
if you 52039
if your 1064
important to 1096
in a 30292
in all 1921
in an 2615
in and 2626
in any 1451
in bed 1228
in case 1762
in charge 1717
in court 882
in every 845
in fact 3211
in five 881
in for 1535
in front 3419
in half 695
in heaven 721
in her 2470
in here 8802
in his 6013
in it 3208
in jail 1002
in law 1556
in life 924
in london 879
in love 5476
in me 1525
in mind 902
in minutes 1246
in my 15410
in new 1390
in no 900
in on 1558
in one 2401
in order 1659
in our 3428
in paris 960
in peace 788
in prison 713
in school 698
in some 1349
in that 6337
in the 99873
in their 1845
in there 8438
in these 880
in this 12720
in those 752
in time 1869
in to 1109
in touch 893
in town 1577
in trouble 1871
in two 1359
in what 736
in which 834
in with 1277
in years 881
in you 1686
in your 12859
inside of 724
inside the 1398
instead of 2191
intend to 932
interested in 2274
into a 4356
into his 731
into it 1182
into my 1308
into that 946
into the 9543
into this 1429
into your 1337
involved in 695
is a 27239
is about 1562
is all 3603
is always 700
is an 3088
is as 718
is at 1158
is being 777
is coming 1081
is dead 1745
is everything 839
is for 2399
is getting 994
is going 4498
is gone 873
is gonna 2206
is good 1536
is great 858
is he 7794
is here 2097
is his 1067
is how 1059
is i 1743
is in 4601
is it 24882
is just 2917
is like 1691
is mine 851
is more 1054
is mr 783
is my 7709
is no 4964
is not 12050
is nothing 1376
is now 1493
is on 2253
is one 2152
is only 1071
is our 2367
is out 796
is over 1935
is really 1291
is right 1321
is she 4491
is so 3948
is something 1334
is still 1870
is that 22126
is the 23806
is there 5416
is this 12293
is to 4894
is too 1532
is true 753
is very 2045
is we 794
is what 3907
is where 1548
is why 1310
is with 840
is wrong 1123
is you 2150
is your 6155
it a 3875
it again 3048
it ain 1289
it all 6007
it and 3722
it as 1623
it at 1279
it away 1203
it back 3220
it be 2308
it because 901
it before 929
it but 1813
it can 2986
it comes 1448
it could 2663
it did 991
it didn 1477
it does 1951
it doesn 5237
it don 837
it down 3093
it easy 2741
it for 4980
it from 2206
it gets 1048
it go 1479
it goes 1165
it going 1168
it had 1116
it happened 1078
it happens 792
it has 3193
it here 1379
it hurts 803
it i 2158
it if 1357
it in 6318
it into 754
it is 27310
it isn 2519
it it 1174
it just 2868
it like 1375
it ll 7758
it look 974
it looks 3002
it made 722
it makes 1671
it may 1531
it means 1914
it might 2439
it must 2191
it myself 738
it never 713
it not 711
it now 2489
it off 3425
it on 4234
it or 1391
it out 7306
it over 1660
it really 1339
it right 2140
it says 1073
it seems 2931
it should 1158
it so 1529
it sounds 1067
it takes 1802
it that 2162
it the 2021
it then 863
it there 823
it this 964
it through 879
it to 11700
it together 702
it too 1389
it took 1076
it true 873
it up 8033
it was 39119
it wasn 4379
it when 1332
it will 5051
it with 3084
it won 2824
it works 851
it would 6167
it wouldn 890
it you 2586
its own 752
jesus christ 1743
join the 739
join us 877
just a 13331
just about 1217
just an 811
just as 2504
just be 1561
just because 1414
just came 887
just can 1269
just do 1528
just don 3157
just fine 818
just for 1707
just get 2136
just give 1618
just go 2129
just going 943
just gonna 1706
just got 2724
just had 977
just have 1755
just in 1071
just keep 995
just leave 1174
just let 1436
just like 6070
just look 828
just need 956
just not 1042
just one 2449
just put 715
just said 870
just say 1784
just sit 772
just so 1166
just stay 791
just take 1660
just tell 1463
just that 2001
just the 3308
just think 1108
just thought 925
just to 2588
just trying 1344
just wanna 905
just want 3204
just wanted 2556
just what 1340
just you 1238
keep a 720
keep an 714
keep him 1074
keep it 2938
keep me 778
keep my 867
keep on 906
keep the 1978
keep them 869
keep you 1121
keep your 2615
kill her 855
kill him 3335
kill me 3252
kill the 1201
kill you 3653
killed him 1440
killed my 833
kind of 17752
kinds of 756
king of 1007
kiss me 815
knew i 956
knew it 1703
knew that 1342
knew what 844
knew you 1755
know a 2354
know about 4600
know all 1271
know and 726
know anything 1691
know but 1523
know everything 726
know he 2328
know her 837
know him 1782
know how 9324
know i 12159
know if 3781
know is 1167
know it 7760
know me 1646
know my 1356
know nothing 796
know she 1130
know something 1283
know that 13358
know the 6007
know there 1063
know they 1342
know this 3228
know we 1897
know what 29847
know when 1837
know where 4437
know who 4805
know why 4156
know you 11830
know your 1444
known as 804
knows what 1280
la la 3497
ladies and 2173
lai lai 1314
las vegas 1229
last night 6211
last one 738
last thing 829
last time 3107
last week 1212
last year 1332
late for 1085
learn to 1014
least i 849
leave a 837
leave her 759
leave him 1309
leave it 1897
leave me 3820
leave the 2230
leave you 1714
left me 738
left the 1363
less than 1481
let go 2430
let her 2145
let him 4026
let it 2089
let me 23662
let the 2241
let them 2198
let this 696
let us 2576
let you 4422
lie to 896
lied to 1007
life and 1331
life i 725
life in 793
life is 2124
life of 731
life to 713
like a 19440
like an 1898
like he 1550
like her 1152
like him 1685
like i 5019
like it 7802
like me 3306
like my 1567
like one 807
like some 1056
like that 15307
like the 7342
like they 1092
like this 11088
like to 14390
like us 708
like we 1859
like what 1576
like you 13145
like your 2347
line of 858
listen i 1810
listen to 8517
listen you 776
listening to 1276
little bit 2842
little girl 2191
little more 1288
little while 796
live here 961
live in 2041
live with 1464
lives in 786
living in 953
ll all 829
ll always 794
ll be 31636
ll bet 951
ll bring 956
ll call 3087
ll come 3041
ll do 5545
ll find 3344
ll get 10030
ll give 3809
ll go 5942
ll have 9664
ll help 1307
ll just 3481
ll keep 954
ll kill 2475
ll know 1023
ll leave 1313
ll let 1287
ll look 942
ll make 3373
ll meet 1004
ll need 1497
ll never 5022
ll only 725
ll pay 1129
ll put 1437
ll say 1353
ll see 7242
ll send 1108
ll show 1655
ll start 757
ll stay 957
ll take 7601
ll talk 1651
ll tell 4928
ll think 826
ll try 1812
ll wait 1028
long ago 725
long as 3510
long enough 877
long have 714
long time 4441
long way 722
look after 900
look around 875
look at 19405
look for 1997
look good 1037
look i 4606
look in 968
look it 899
look like 5459
look out 1780
look so 1112
look what 1517
look who 1037
look you 1260
looked at 737
looked like 766
looking at 3068
looking for 8684
looks like 6849
los angeles 825
lost my 1006
lot more 913
lot of 11228
lot to 887
lots of 2243
love and 804
love her 1287
love him 1071
love is 1494
love it 1568
love me 2209
love that 978
love the 798
love to 2634
love with 3068
love you 8808
loves you 788
ma am 4485
made a 3598
made it 2785
made me 1772
made the 1275
made up 723
made you 1088
make a 7400
make an 904
make any 1008
make him 1097
make it 8500
make me 4215
make sure 3564
make that 801
make the 3048
make them 807
make this 1236
make up 1504
make you 3590
make your 992
makes a 852
makes it 895
makes me 1749
makes you 1996
making a 1446
man and 1352
man i 2312
man in 2141
man is 1543
man of 859
man on 1048
man that 852
man to 990
man who 3134
man with 822
man you 1690
many of 1101
many people 1057
many times 1323
many years 768
marry me 1037
marry you 726
matter how 859
matter of 2387
matter what 1388
matter with 1587
may be 4628
may have 2327
may i 5169
may not 1888
maybe a 860
maybe he 2128
maybe i 4331
maybe it 2595
maybe not 750
maybe she 974
maybe that 738
maybe they 1011
maybe we 3027
maybe you 4702
me a 12868
me about 2836
me again 1495
me all 1541
me alone 1898
me an 878
me and 7525
me as 1527
me ask 859
me at 1632
me back 1643
me but 1661
me do 1470
me down 1593
me feel 1090
me for 3864
me from 1083
me get 1671
me go 2484
me he 1211
me help 847
me here 1592
me how 1407
me i 4994
me if 1772
me in 5766
me into 927
me is 915
me it 1468
me just 916
me know 957
me like 2169
me man 816
me more 713
me my 1369
me not 823
me now 1981
me of 1745
me off 1198
me on 1989
me one 1512
me or 1358
me out 4580
me please 885
me right 1023
me see 1870
me sir 1423
me so 1300
me some 1713
me something 1174
me take 742
me tell 1892
me that 6909
me the 7082
me there 889
me this 1675
me to 19101
me too 3303
me up 2996
me what 3985
me when 1429
me where 943
me who 798
me why 835
me with 2150
me you 4844
me your 2538
mean anything 706
mean he 1054
mean i 3445
mean it 3120
mean that 1952
mean the 1263
mean to 2601
mean we 1121
mean what 918
mean you 3374
means that 706
meant to 1327
meet him 805
meet me 1032
meet you 3387
member of 979
members of 732
men and 881
men are 1291
merry christmas 861
met you 796
middle of 2216
might as 1085
might be 4448
might have 2682
might not 1074
million dollars 805
mind if 1729
minutes to 880
miss you 1543
missed you 1093
mm hmm 3104
mom and 707
money and 963
money for 941
money to 1265
months ago 757
more about 698
more important 739
more like 1454
more of 1573
more than 7516
more time 1571
more to 1135
most important 995
most of 2552
mother and 998
move it 1712
move on 1262
move out 696
mr lebowski 1532
mr president 963
mrs french 785
much as 1676
much better 1308
much for 1173
much i 866
much is 812
much more 1468
much of 1595
much time 1310
much to 1603
much you 808
music playing 756
must be 10633
must go 1261
must have 5263
must not 735
must ve 1369
my ass 1591
my baby 1222
my back 1177
my best 2075
my body 744
my boy 1160
my brother 2741
my business 943
my car 1223
my dad 2438
my daughter 2463
my dear 2493
my eyes 1885
my face 1251
my family 2229
my father 6838
my fault 1919
my first 1465
my friend 3933
my friends 1836
my fucking 958
my god 9784
my hair 829
my hand 1523
my hands 979
my head 2717
my heart 3217
my home 767
my house 1754
my husband 2324
my job 1914
my lady 894
my last 908
my legs 710
my life 7904
my little 1518
my lord 2134
my love 1445
my men 928
my mind 2601
my mom 1940
my money 1436
my mother 4634
my name 4972
my new 920
my office 1292
my old 906
my own 4788
my parents 1518
my people 1250
my place 1225
my point 753
my room 1162
my sister 1663
my son 3553
my soul 699
my time 1071
my uncle 751
my way 2963
my whole 939
my wife 5344
my word 897
my work 772
name is 4763
name of 2214
name was 770
near the 1165
need a 6567
need for 796
need help 866
need is 765
need it 1473
need me 853
need some 1933
need that 797
need the 1254
need to 13566
need you 3550
need your 1627
needs a 1027
needs to 1107
never be 1605
never been 2312
never do 738
never even 980
never get 1167
never gonna 758
never had 1320
never have 1383
never heard 1102
never knew 702
never know 1086
never let 744
never mind 2333
never saw 847
never see 989
never seen 2256
never thought 1097
never told 728
new year 858
new york 3936
next door 956
next time 2351
next to 1818
next week 1355
nice and 801
nice to 3617
night and 1196
night i 790
night of 811
no but 1794
no choice 1213
no don 1194
no doubt 892
no good 1675
no he 1926
no i 16660
no idea 2862
no it 5661
no longer 2065
no man 1125
no matter 2344
no money 924
no more 5256
no need 1347
no no 18855
no not 2628
no one 10372
no other 1082
no problem 2334
no reason 1352
no right 782
no she 895
no sir 2414
no thank 1358
no thanks 1958
no that 1851
no the 778
no they 972
no time 1909
no use 823
no wait 925
no way 4019
no we 1851
no you 4941
none of 3304
not a 12456
not about 868
not afraid 813
not all 1123
not an 1301
not as 1509
not at 2192
not bad 1399
not be 3534
not coming 729
not enough 897
not even 3359
not exactly 1299
not for 2288
not getting 795
not going 6530
not gonna 5882
not good 1398
not guilty 1010
not have 2141
not here 2179
not in 3612
not interested 862
not just 1979
not know 1930
not like 2748
not me 1393
not much 1311
not my 2888
not now 1224
not on 1363
not one 1066
not only 1538
not quite 773
not really 2300
not right 852
not so 2263
not supposed 806
not sure 2188
not that 3943
not the 7199
not there 736
not this 730
not to 7561
not too 1774
not true 1262
not very 893
not want 896
not what 1853
not with 902
not yet 2415
not you 1803
not your 1942
nothing but 1779
nothing else 714
nothing i 950
nothing more 877
nothing to 4841
nothing wrong 728
now and 1800
now but 736
now don 877
now get 978
now go 751
now he 1743
now i 8884
now if 1725
now in 781
now is 1262
now it 2540
now let 1691
now listen 1016
now look 988
now on 1662
now that 3730
now the 2202
now there 752
now they 965
now this 1095
now we 3703
now what 2411
now you 8016
number of 994
number one 1188
o clock 1542
o neill 870
of a 25320
of all 5361
of an 2597
of any 1009
of being 1293
of coffee 850
of course 18923
of death 1288
of em 1077
of everything 775
of fact 935
of god 1288
of her 4300
of here 9008
of him 3514
of his 6430
of it 10962
of its 778
of life 2115
of love 1313
of me 6232
of mine 1965
of money 1693
of my 14620
of one 844
of our 6588
of people 2255
of shit 1393
of some 1229
of something 889
of tea 749
of that 8034
of the 74815
of their 2153
of them 8799
of there 1456
of these 4137
of thing 1016
of things 1607
of this 13002
of those 4765
of time 2655
of town 1218
of trouble 867
of us 9254
of war 712
of water 763
of what 2712
of work 919
of years 707
of you 15969
of your 14812
of yours 2451
of yourself 1092
off a 952
off and 1332
off me 1231
off my 1116
off of 947
off the 7019
off this 980
off to 1955
off with 1039
off your 1457
oh and 1007
oh boy 1030
oh but 767
oh come 1912
oh dear 910
oh don 813
oh god 5272
oh good 971
oh he 904
oh i 9101
oh it 2564
oh look 974
oh man 1941
oh my 10584
oh no 8014
oh oh 1756
oh please 1015
oh really 726
oh shit 2049
oh so 711
oh sure 748
oh thank 1167
oh that 3272
oh the 1019
oh this 889
oh well 2027
oh what 1026
oh yeah 7001
oh yes 3787
oh you 4149
ok i 922
okay i 2461
okay let 833
okay okay 1160
okay you 791
old friend 772
old lady 697
old man 4131
on a 13056
on all 899
on an 1123
on and 1527
on board 843
on come 1588
on earth 1753
on fire 885
on get 807
on her 2712
on here 1696
on him 2243
on his 4459
on i 1452
on in 2494
on it 5599
on let 1768
on man 1129
on me 5158
on my 9062
on now 1237
on one 1117
on our 2546
on out 923
on that 4944
on the 54157
on their 1571
on them 892
on this 6923
on time 798
on to 2247
on top 1328
on tv 1457
on us 1172
on what 1040
on with 1264
on you 6819
on your 8979
once a 706
once again 704
once i 799
once in 987
once you 939
one and 1079
one can 1217
one day 3393
one for 1300
one i 1199
one in 1631
one is 1989
one last 878
one man 1253
one minute 1242
one more 3567
one night 964
one of 19652
one that 2139
one thing 4313
one time 1069
one to 1561
one two 1853
one way 1005
one who 3752
one will 1052
one with 1134
one you 1051
only a 2430
only got 781
only have 737
only one 4859
only the 1433
only thing 1739
only to 740
only way 1440
only you 881
open it 967
open the 2850
open up 1499
open your 846
or a 2906
or anything 792
or do 752
or i 2982
or is 1022
or later 740
or maybe 1006
or no 705
or not 3445
or something 4147
or the 2696
or two 1107
or we 1279
or what 1831
or you 2418
order to 1295
other day 866
other people 991
other side 1180
other way 1067
ought to 2585
our first 779
our lives 1021
our own 1760
our way 930
out a 1689
out all 745
out and 2969
out at 799
out for 3179
out here 3724
out i 907
out in 2580
out my 827
out of 42190
out on 2930
out that 1342
out the 4775
out there 6499
out to 3408
out what 1489
out who 725
out with 2911
out you 995
out your 711
outside the 1059
outta here 2772
over a 1564
over and 1527
over at 708
over for 710
over here 4575
over it 1143
over the 6005
over there 5919
over to 2207
owe me 782
owe you 1127
paid for 769
pair of 1206
pardon me 1149
part of 6124
past the 703
pay for 2038
pay the 788
pay you 943
people are 2313
people have 982
people in 1335
people like 796
people to 1143
people who 1968
people will 732
perhaps i 937
perhaps you 1302
phone call 813
phone ringing 820
pick up 2282
picked up 1104
picture of 973
piece of 3702
place for 836
place in 880
place is 1298
place to 1800
play the 936
play with 1089
playing with 879
please come 758
please don 3092
please let 791
please tell 758
plenty of 2159
point is 1195
point of 1041
power to 963
prepared to 748
pretty good 1443
pretty much 830
problem is 1016
problem with 1305
promise me 857
promise you 859
proud of 1961
prove it 746
pull it 724
pull over 807
pull the 807
put a 2045
put him 1504
put in 983
put it 4472
put me 1099
put my 1041
put on 1611
put some 768
put that 1537
put the 3184
put them 1145
put this 1147
put up 872
put you 1294
put your 2847
question is 772
quite a 2600
ran away 707
re a 11930
re about 910
re all 6083
re always 1011
re an 1319
re at 1096
re back 972
re being 1153
re both 907
re coming 1798
re crazy 785
re dead 1095
re doing 4105
re getting 2172
re goin 701
re going 11602
re gonna 15110
re good 1110
re having 1065
re here 4059
re in 6392
re just 4886
re kidding 830
re leaving 893
re like 927
re looking 2515
re lucky 1046
re making 1260
re my 1675
re not 23196
re off 718
re on 3820
re only 701
re out 1965
re ready 1131
re really 1336
re right 4927
re saying 1706
re so 2883
re still 2575
re supposed 1444
re sure 756
re taking 1060
re talking 2361
re the 7496
re thinking 754
re too 1476
re trying 1600
re up 928
re very 1501
re welcome 1582
re wrong 1117
re you 1882
read it 1554
read the 1345
ready for 2144
ready to 4418
realize that 727
really do 706
really don 1075
really good 1211
really like 1009
really sorry 777
really think 1279
really want 1264
reason to 1232
reason why 770
remember me 886
remember that 1893
remember the 1513
remember what 883
remember when 954
remember you 789
remind me 753
remind you 712
reminds me 883
report to 758
responsible for 1274
rest of 4461
return to 1331
rid of 2735
right about 769
right all 1197
right and 695
right away 2181
right back 2066
right down 759
right for 741
right here 5232
right i 2803
right in 1880
right let 1151
right now 10367
right on 1095
right out 757
right over 1051
right then 753
right there 3642
right thing 1050
right to 3153
right up 895
right we 857
right you 1341
room and 864
room for 936
run away 1220
run out 738
said he 2904
said i 3367
said it 2790
said no 893
said she 1151
said that 3833
said the 1062
said to 1463
said we 930
said you 3714
same as 954
same thing 1803
same time 921
same way 827
save the 935
saw a 888
saw her 875
saw him 1441
saw it 1324
saw that 711
saw the 1650
saw you 1769
say a 1141
say about 860
say anything 2126
say good 768
say goodbye 837
say he 1250
say hello 937
say i 2907
say it 4410
say no 1089
say so 953
say something 1773
say that 6943
say the 1551
say this 1107
say to 1466
say we 1450
say what 1016
say you 3063
saying that 1443
says he 1390
says it 1001
says that 853
says you 967
scared of 728
see a 2775
see anything 879
see her 2168
see him 3122
see how 2406
see i 2214
see if 3501
see it 4719
see me 3223
see my 1219
see that 5120
see the 6535
see them 1318
see this 1952
see us 770
see what 5439
see ya 928
see you 20227
see your 2021
seeing you 966
seem to 2946
seemed to 706
seems like 887
seems to 2620
seen a 1030
seen him 1294
seen it 1103
seen the 1031
seen you 1156
send a 814
send me 747
send you 850
sense of 1429
sent me 819
set up 1518
sex with 698
shall be 1171
shall i 1873
shall we 2309
she can 2216
she could 1176
she did 1105
she didn 1909
she does 780
she doesn 2186
she gets 748
she got 1047
she had 2158
she has 2815
she is 5492
she just 1219
she knows 822
she ll 4379
she must 782
she never 830
she said 2203
she says 1097
she told 808
she wanted 701
she wants 1512
she was 9835
she went 752
she will 1292
she won 925
she would 1090
shoot me 736
shoot you 858
should be 7192
should do 835
should get 1159
should go 1838
should have 4325
should i 3529
should know 1087
should not 700
should take 806
should ve 1931
should we 1395
show me 1943
show up 1012
show you 3454
showed up 742
shut it 829
shut the 1371
shut up 7426
sick of 1075
side of 2223
sign of 993
since i 2426
since the 1631
since we 1051
since when 717
since you 1931
sir i 1953
sir wilfrid 992
sit down 6619
sit here 928
six months 1119
size of 716
sleep with 843
slow down 976
so are 812
so bad 1241
so beautiful 751
so did 846
so do 1213
so don 962
so far 1744
so glad 861
so good 1974
so happy 1066
so hard 956
so he 3235
so how 2298
so i 12793
so if 1628
so is 793
so it 3066
so let 1182
so long 2686
so many 2472
so much 7694
so nice 776
so now 1261
so she 948
so sorry 2171
so that 3855
so the 1977
so they 1810
so this 1158
so uh 710
so we 4293
so well 798
so what 8102
so when 972
so where 1142
so who 724
so why 1457
so you 12461
some help 734
some kind 2887
some money 1069
some more 1605
some of 4872
some other 786
some people 1566
some sleep 769
some sort 1082
some things 788
some time 1677
somebody else 1294
someone else 2194
someone to 1110
someone who 1637
something about 1931
something else 2121
something for 1244
something i 2302
something in 1086
something like 1689
something that 1787
something to 4580
something wrong 1412
something you 1573
sometimes i 1559
son of 4370
soon as 3378
sooner or 732
sorry about 1889
sorry but 1359
sorry for 1680
sorry i 4025
sorry sir 970
sorry to 2234
sort of 5346
sound like 983
sounds like 1877
speak to 2345
speak with 805
spend the 865
stand by 1454
stand up 1234
start a 820
start with 996
started to 767
starting to 1222
state of 898
stay away 1500
stay here 3322
stay in 1556
stay out 1029
stay with 1913
still a 1277
still alive 1062
still be 1033
still got 828
still have 1850
still here 934
still in 1421
stop him 818
stop it 4319
stop that 899
stop the 1528
such a 7809
such an 806
such as 881
suggest you 797
suppose i 801
suppose you 1023
supposed to 8973
sure he 1434
sure i 2196
sure it 1729
sure of 725
sure that 1938
sure they 872
sure we 779
sure you 4873
swear to 973
take a 11421
take care 6792
take her 1690
take him 2390
take it 10326
take me 3008
take my 2197
take off 1429
take over 935
take some 819
take that 2272
take the 7158
take them 1211
take this 3234
take us 983
take you 3348
take your 3594
taking a 856
taking the 910
talk about 5916
talk to 13978
talk with 768
talked about 815
talked to 1518
talkin about 826
talking about 10454
talking to 3567
taught me 739
teach you 962
tell her 2968
tell him 6069
tell me 20910
tell the 2019
tell them 3042
tell us 3080
tell you 20408
tell your 860
telling me 2183
telling you 2993
tells me 922
ten minutes 819
ten years 1039
than a 2507
than i 2250
than me 722
than that 2293
than the 2176
than we 799
than you 2947
thank god 1606
thank you 37611
thanks a 879
thanks for 3200
thanks to 1181
that a 3751
that again 997
that ain 831
that all 1900
that and 1203
that are 996
that at 717
that be 1007
that before 711
that big 710
that boy 893
that but 794
that can 1883
that case 697
that could 1221
that day 1140
that doesn 1630
that don 777
that door 775
that for 2337
that girl 1291
that guy 2458
that has 1032
that he 7121
that his 853
that i 19833
that if 2062
that in 2314
that is 11527
that it 5872
that just 746
that kid 798
that kind 1409
that little 1338
that ll 2416
that makes 1605
that man 1830
that mean 1684
that means 2355
that might 746
that money 894
that much 1124
that must 824
that my 1675
that night 1449
that no 783
that old 911
that on 725
that one 3358
that out 807
that really 757
that right 1834
that she 3016
that shit 1161
that so 921
that sounds 1024
that stuff 1166
that that 1579
that the 9510
that there 2260
that they 3250
that thing 1888
that this 2709
that time 1094
that to 2467
that too 998
that up 703
that was 12979
that wasn 946
that way 4620
that we 8431
that what 2399
that when 1161
that will 2018
that woman 886
that would 3513
that you 22754
that your 2046
the air 2503
the airport 1038
the american 944
the answer 1562
the army 1167
the ass 1051
the baby 2178
the back 3635
the bad 787
the bag 708
the ball 1705
the bank 1189
the bar 1347
the bathroom 1663
the beach 1191
the bed 746
the beginning 1411
the best 8210
the big 3619
the biggest 1050
the bird 856
the black 1048
the blood 1436
the board 1033
the boat 1534
the body 2186
the bomb 976
the book 1779
the boss 1231
the bottom 1374
the box 780
the boy 3266
the boys 1131
the brain 836
the bride 789
the bridge 2092
the building 1258
the bus 1364
the camera 800
the captain 1910
the car 6749
the case 2871
the chance 844
the child 1027
the children 1367
the city 2907
the club 1030
the company 759
the computer 760
the cops 1851
the corner 1309
the country 1605
the court 1264
the crew 827
the dark 1080
the day 4447
the dead 1238
the deal 1397
the death 962
the desert 719
the details 753
the devil 1546
the difference 1205
the doctor 2221
the dog 1110
the door 6163
the dude 1252
the earth 1963
the edge 795
the elevator 747
the end 5501
the enemy 1225
the entire 2089
the evening 817
the evidence 934
the eyes 784
the face 1296
the fact 2029
the family 1752
the father 1094
the fbi 879
the federation 744
the field 888
the final 965
the fire 1522
the first 11556
the floor 1962
the food 1319
the front 1935
the fuck 9122
the fucking 3662
the future 2136
the game 2467
the gate 1518
the general 1220
the girl 3178
the girls 1205
the goa 1152
the goddamn 724
the good 2322
the government 968
the great 2322
the greatest 1541
the ground 1772
the gun 2575
the guy 5089
the guys 1046
the hall 890
the hand 720
the head 1935
the heart 1580
the heat 759
the hell 12755
the hole 816
the hospital 2527
the hotel 1256
the house 5001
the human 1089
the idea 1879
the island 780
the job 2627
the judge 967
the jury 931
the key 1869
the keys 832
the kid 2072
the kids 1741
the killer 810
the kind 1641
the king 2899
the kitchen 1144
the knife 863
the lady 1246
the lake 731
the land 1208
the last 8599
the law 1900
the least 723
the left 1845
the letter 741
the life 1098
the light 1833
the lights 884
the line 2520
the list 823
the little 2443
the lord 1344
the love 865
the main 1123
the man 6422
the master 1072
the matter 5781
the men 1886
the middle 3013
the mission 738
the moment 2035
the money 8471
the monster 746
the moon 2154
the more 1612
the morning 3380
the most 6530
the mother 701
the movie 743
the movies 816
the murder 989
the music 1020
the name 3220
the national 807
the new 3772
the news 1195
the next 5960
the night 4447
the north 948
the number 1481
the ocean 963
the office 1521
the old 5073
the one 10092
the ones 1181
the only 10969
the other 10423
the others 2346
the pain 1093
the paper 970
the papers 719
the park 869
the part 836
the party 1743
the past 2207
the people 3417
the perfect 850
the person 827
the phone 4184
the picture 1002
the place 3001
the plan 880
the plane 1419
the planet 1326
the point 3507
the police 5681
the poor 1107
the power 2036
the president 1808
the press 800
the price 903
the prisoner 1124
the problem 2326
the prosecution 699
the public 719
the queen 1904
the question 2089
the radio 835
the rain 696
the real 2176
the reason 1363
the red 939
the rest 6362
the right 6847
the river 1764
the road 2475
the roof 799
the room 2455
the rules 1079
the same 15109
the scene 964
the school 998
the sea 1738
the second 1993
the secret 703
the ship 1843
the shit 936
the show 1489
the shuttle 999
the side 1218
the situation 1124
the size 788
the sky 1575
the son 1148
the sound 824
the south 716
the stairs 697
the stars 1006
the state 1535
the station 1169
the store 806
the story 1913
the street 3062
the streets 1017
the stuff 917
the subject 763
the sun 2576
the surface 1085
the system 807
the table 1603
the tape 1138
the team 1162
the th 1967
the the 720
the thing 1985
the things 1439
the third 1300
the three 814
the time 9951
the top 2016
the town 841
the train 1261
the trouble 791
the truck 796
the truth 7774
the tv 761
the two 2519
the uh 826
the united 1285
the universe 760
the usual 732
the very 1553
the village 1154
the wall 1232
the war 2530
the water 2477
the way 17564
the wedding 1246
the west 902
the white 1144
the whole 7718
the wind 1205
the window 1856
the woman 1735
the woods 920
the word 2024
the words 716
the work 1009
the world 11774
the worst 1823
the wrong 3259
the year 881
the young 970
their own 1439
their way 815
them a 820
them all 1525
them and 1359
them back 799
them for 1044
them in 2219
them off 703
them on 1113
them out 1431
them the 889
them to 4141
them up 1311
then he 2421
then i 8093
then it 1681
then she 821
then the 1670
then there 785
then they 1690
then we 3404
then what 2066
then why 1693
then you 6432
there a 1815
there and 3266
there any 1188
there anything 1047
there are 9007
there for 1503
there he 1345
there i 951
there in 1902
there is 11300
there isn 889
there it 1191
there ll 1305
there must 952
there now 748
there she 741
there they 740
there to 1287
there was 9345
there we 780
there were 2727
there will 1466
there with 1159
there you 4286
these are 3147
these days 1549
these guys 1767
these men 902
these people 2350
these things 1827
these two 808
they all 1412
they are 7386
they call 1123
they can 4582
they come 1504
they could 1578
they did 1536
they didn 1732
they do 2445
they don 4350
they found 960
they get 1523
they go 983
they got 2790
they had 1963
they have 4542
they just 1423
they killed 701
they know 1354
they ll 8261
they look 887
they make 948
they might 767
they must 1017
they need 779
they never 884
they put 739
they re 37377
they said 1344
they say 3220
they should 961
they think 1181
they took 1066
they ve 5432
they want 2816
they were 8038
they will 2276
they won 1562
they would 1353
thing about 908
thing for 788
thing i 2543
thing in 979
thing is 2207
thing that 1848
thing to 1976
thing we 707
thing you 1663
things are 1363
things i 960
things in 869
things like 777
things that 1296
things to 1097
things you 916
think about 5765
think he 5232
think i 15592
think it 8659
think of 5794
think she 2169
think so 5132
think that 6533
think the 2301
think there 1144
think they 2606
think this 2376
think we 6318
think you 13404
thinking about 2762
thinking of 1433
this a 1785
this afternoon 1166
this all 1018
this and 1186
this before 800
this but 1008
this case 1518
this could 1153
this country 1166
this day 806
this evening 883
this for 1950
this game 788
this girl 1086
this guy 5636
this has 1358
this house 1352
this i 1082
this in 1090
this is 67379
this isn 3306
this job 927
this kid 934
this kind 864
this little 1199
this man 3227
this morning 4115
this on 958
this one 6520
this out 1120
this place 4276
this planet 752
this room 1194
this ship 1005
this shit 1593
this stuff 1387
this the 1307
this thing 4455
this time 5322
this to 3220
this town 1070
this up 918
this was 3645
this way 5166
this whole 1588
this will 1888
this woman 1031
this world 1555
this year 910
this you 709
this your 1012
those are 1475
those guys 1102
those people 1028
those things 1172
those two 752
those who 1659
though i 913
thought about 1099
thought he 1213
thought i 4080
thought it 2723
thought of 1424
thought that 1695
thought we 1529
thought you 7003
thousands of 907
three days 1469
three four 828
three of 951
three weeks 738
three years 1106
through a 995
through it 695
through the 5853
through this 991
throw it 707
till i 900
till the 747
till we 704
till you 953
time ago 1045
time and 1325
time for 4098
time he 806
time i 4831
time in 1318
time is 1753
time it 764
time of 1928
time to 7546
time we 1898
time with 1018
time you 3666
tired of 1630
to a 10745
to all 1538
to an 1538
to another 807
to answer 826
to anyone 718
to ask 4356
to be 54497
to beat 761
to become 1147
to bed 2213
to believe 2653
to blow 950
to break 1470
to bring 2491
to build 832
to buy 2405
to call 3552
to carry 788
to catch 1070
to change 1699
to check 1198
to come 8715
to cut 1064
to dance 1047
to deal 936
to death 1891
to destroy 891
to die 3667
to discuss 847
to do 33017
to drink 1507
to drive 1004
to each 770
to eat 2881
to end 1048
to explain 1385
to face 999
to feel 1229
to fight 1970
to figure 838
to find 8122
to finish 1068
to fix 711
to fly 759
to follow 949
to forget 841
to get 26854
to give 6241
to go 24633
to god 1046
to hang 763
to happen 1760
to have 13345
to hear 4466
to hell 1541
to help 6577
to her 5920
to hide 1189
to him 8173
to his 3262
to hit 773
to hold 1520
to hurt 1089
to it 4013
to join 1340
to just 712
to keep 5888
to kill 6040
to know 12989
to learn 1566
to leave 4494
to let 2928
to listen 916
to live 3657
to london 723
to look 3859
to lose 1774
to love 1430
to make 13504
to marry 1860
to me 30302
to meet 6706
to miss 793
to move 2099
to my 7848
to myself 888
to new 1061
to offer 735
to one 1223
to open 1133
to our 2589
to pass 704
to pay 2756
to pick 1480
to play 3475
to protect 1751
to prove 1122
to pull 922
to put 3698
to reach 847
to read 1403
to remember 1078
to return 937
to run 1988
to save 2839
to say 13713
to school 1282
to see 23372
to sell 993
to send 1406
to set 942
to share 791
to shoot 1168
to show 2514
to sing 761
to sit 1324
to sleep 2725
to some 819
to someone 730
to speak 2324
to spend 1115
to stand 873
to start 2278
to stay 4354
to stop 3640
to take 12346
to talk 10162
to tell 11908
to thank 1236
to that 3764
to the 59161
to their 1123
to them 2628
to think 4360
to this 4465
to throw 836
to try 2478
to turn 1833
to understand 1899
to us 3904
to use 3032
to visit 787
to wait 2038
to walk 1441
to watch 1830
to wear 1074
to what 1316
to win 1259
to work 5910
to worry 1592
to write 1111
to you 27441
to your 9631
to yourself 851
today i 739
told her 905
told him 2047
told me 8333
told them 937
told us 786
told you 10336
tomorrow morning 947
tomorrow night 981
too bad 1908
too far 990
too good 895
too late 2924
too long 1270
too many 1569
too much 5391
too old 903
took a 1466
took him 728
took it 743
took me 973
took the 1270
top of 1972
touch me 906
tried to 4502
trust me 2566
trust you 966
truth is 1304
try and 1840
try it 1736
try to 6706
tryin to 884
trying to 14173
turn around 1257
turn it 1259
turn on 711
turn the 973
turn to 748
turns out 703
two days 1416
two hours 1137
two minutes 812
two of 2384
two three 1758
two weeks 1251
two years 1367
uh huh 2324
uh i 2227
uh no 718
uh oh 1100
uh uh 1237
uh you 1119
um i 1022
unable to 819
under arrest 706
under the 3084
understand it 957
understand that 1820
understand the 801
understand what 1021
understand you 964
united states 1372
unless you 1506
until i 1500
until the 1475
until we 1308
until you 1561
up a 4205
up all 1009
up and 6044
up at 1427
up for 3180
up here 3786
up his 746
up i 837
up in 4687
up like 866
up man 830
up my 1645
up on 3563
up the 6648
up there 4990
up this 854
up to 9381
up with 6173
up you 793
up your 2088
us a 2498
us all 1860
us and 1249
us for 910
us here 797
us in 1908
us out 1181
us that 695
us the 1552
us to 5247
us with 746
use a 1409
use it 1632
use the 2186
use your 1442
used to 9293
ve already 1665
ve always 1859
ve been 21592
ve come 2044
ve done 3712
ve ever 2058
ve found 956
ve given 765
ve gone 875
ve got 25469
ve gotta 1704
ve had 4168
ve heard 2218
ve just 1791
ve known 1096
ve lost 1605
ve made 1613
ve never 5726
ve only 982
ve seen 4213
ve taken 804
ve told 847
very good 3593
very happy 878
very important 1060
very much 4474
very nice 1901
very very 1354
very well 3102
wait a 6840
wait for 3244
wait here 889
wait till 1351
wait until 699
wait wait 2160
waiting for 4741
wake up 3172
walk away 785
wanna be 1847
wanna do 863
wanna get 761
wanna go 1517
wanna know 1206
wanna see 902
wanna talk 821
want a 4713
want any 696
want her 925
want him 1271
want it 2492
want me 5989
want my 1444
want some 1663
want that 1164
want the 2529
want them 737
want this 852
want to 50010
want us 1027
want you 9874
want your 958
wanted me 745
wanted to 13417
wanted you 761
wants me 733
wants to 6372
warn you 799
was a 22167
was about 1164
was afraid 943
was all 1853
was always 900
was an 3056
was at 885
was born 1465
was dead 743
was doing 909
was going 2841
was gonna 2345
was he 1195
was here 1218
was his 1085
was hoping 924
was i 1904
was in 5846
was it 4288
was just 6804
was killed 1201
was like 1884
was looking 930
was more 715
was my 2753
was never 820
was no 1998
was not 2355
was nothing 712
was on 2006
was one 1186
was only 1240
was really 1356
was right 1696
was she 797
was so 3017
was something 810
was still 833
was supposed 950
was talking 740
was that 4681
was the 10045
was there 1821
was thinking 1425
was this 1464
was to 1726
was too 1177
was trying 946
was very 1766
was with 1015
was wondering 923
was wrong 1138
was you 1120
was your 2234
watch it 1061
watch out 1634
watch the 1543
watch this 707
watch your 1358
way back 799
way he 1091
way i 2615
way it 1360
way of 1914
way out 1650
way that 737
way they 820
way to 7136
way we 1090
way you 3188
we all 3970
we are 14230
we both 1298
we call 927
we came 922
we can 21765
we come 814
we could 6706
we couldn 758
we did 2331
we didn 2387
we do 6884
we doing 772
we don 9321
we find 1332
we found 1651
we get 4953
we go 6663
we going 1894
we gonna 1641
we got 11029
we gotta 3031
we had 4920
we have 22907
we haven 1836
we just 4474
we know 4550
we ll 30560
we lost 971
we made 1017
we make 942
we may 1244
we met 1022
we might 1523
we must 4222
we need 7476
we never 1260
we only 715
we re 63275
we really 862
we saw 789
we say 714
we see 934
we shall 968
we should 6430
we start 749
we still 1176
we take 1161
we talk 697
we think 1009
we thought 990
we used 849
we ve 18484
we want 3073
we went 1269
we were 10668
we will 5109
we won 2065
we would 1517
welcome to 2076
well as 1626
well at 700
well don 722
well done 1032
well he 2088
well how 1002
well i 18726
well if 2502
well it 5673
well let 1492
well maybe 1264
well no 697
well now 1124
well she 1022
well that 5233
well the 1817
well then 2076
well there 1486
well they 1487
well this 1276
well uh 770
well we 3246
well well 1096
well what 3069
well why 787
well yeah 742
well you 7531
went out 1111
went to 4609
were a 2584
were all 864
were going 1540
were gonna 1124
were here 739
were in 2109
were just 1437
were not 771
were on 767
were right 1293
were so 863
were the 1802
were there 889
were to 770
were you 5591
what a 7773
what about 10579
what am 2251
what an 755
what are 30487
what can 3213
what could 827
what did 9717
what do 29786
what does 4412
what else 2228
what exactly 758
what for 1238
what happened 11235
what happens 3159
what have 3122
what he 5941
what i 25339
what if 5596
what is 19872
what it 6038
what kind 3632
what ll 913
what makes 1564
what re 1039
what she 2067
what should 882
what that 1713
what the 16056
what they 4503
what this 1655
what time 1579
what to 3425
what was 5420
what we 6861
what were 1350
what will 1998
what would 2652
what you 24779
what your 913
whatever it 1268
whatever you 2276
when a 1091
when are 706
when did 1598
when do 1010
when he 5514
when i 17998
when it 3003
when my 773
when she 2279
when the 5085
when they 3681
when was 730
when we 6027
when will 849
when you 18074
where are 9691
where did 2993
where do 2802
where have 988
where he 2291
where i 3512
where is 6928
where it 1608
where she 967
where the 4817
where they 1731
where to 1170
where was 696
where we 2612
where were 1146
where you 6504
which i 1317
which is 2964
which means 918
which one 1581
which you 838
while i 1963
while we 860
while you 1809
who am 775
who are 6471
who can 1689
who cares 882
who could 860
who did 1309
who do 1373
who else 775
who had 793
who has 1383
who have 922
who he 765
who i 2326
who is 7102
who knows 1940
who said 745
who the 2358
who told 719
who wants 815
who was 2966
who will 1390
who would 1305
who you 2670
whoa whoa 2251
whole life 1174
whole thing 1431
whole world 882
why am 797
why are 6480
why can 1443
why did 4632
why didn 3334
why do 5589
why does 1061
why don 11642
why he 1121
why i 5555
why is 2624
why it 897
why not 5641
why should 1974
why the 1495
why they 971
why we 1696
why would 3025
why you 5318
wife and 1128
will be 19192
will come 1819
will die 889
will do 1771
will find 1052
will get 1237
will give 959
will go 1414
will happen 744
will have 2694
will i 1280
will it 1108
will kill 712
will make 1221
will never 2019
will not 4705
will see 1081
will take 2017
will tell 747
will we 749
will you 12079
willing to 1478
wish i 2339
wish to 1430
wish you 1681
with a 16473
with all 2909
with an 1769
with her 4938
with him 7110
with his 3024
with it 5174
with me 16455
with my 6000
with no 1309
with one 1340
with our 1270
with some 1242
with someone 874
with that 6111
with the 25701
with their 1136
with them 2597
with these 1313
with this 5734
with those 946
with us 4466
with what 1073
with you 19959
with your 6851
within the 700
without a 2324
without me 810
without the 996
without you 1042
woman who 923
wonder if 1003
wonder what 793
wondering if 766
work for 1902
work in 986
work on 1039
work out 1068
work to 796
work with 1356
working for 883
working on 1586
working with 820
world is 950
world of 796
worried about 1608
worry about 3934
worse than 924
would be 10012
would do 1122
would have 5772
would he 825
would i 2017
would it 744
would like 3056
would make 856
would never 1691
would not 1332
would say 804
would take 767
would ve 2072
would you 14030
wrong with 4134
y all 1444
yeah and 1025
yeah but 2839
yeah he 1217
yeah i 10344
yeah it 2163
yeah right 1118
yeah sure 1170
yeah that 2177
yeah we 1163
yeah well 2189
yeah yeah 4014
yeah you 2295
year old 1413
years ago 4184
years and 734
years of 1429
years old 2066
yes and 937
yes but 2241
yes he 1241
yes i 8549
yes it 3189
yes of 1080
yes sir 9828
yes that 1178
yes we 1118
yes yes 2235
yes you 2239
you a 12304
you about 3452
you again 2838
you ain 1671
you all 8651
you alone 819
you already 919
you always 2194
you an 1081
you and 14874
you any 969
you are 33670
you around 1012
you as 1772
you ask 2129
you asked 1128
you at 2875
you back 2586
you bastard 984
you be 3254
you because 774
you been 3962
you before 793
you believe 2740
you bet 993
you better 3167
you both 1115
you bring 1421
you brought 1032
you but 3239
you call 3196
you called 826
you came 2543
you can 48247
you cannot 1337
you care 1481
you come 5988
you coming 852
you could 10543
you couldn 1606
you crazy 1514
you did 7310
you didn 8923
you die 752
you do 19989
you doin 1446
you doing 17262
you don 34096
you done 1492
you down 1449
you eat 751
you even 925
you ever 6383
you expect 1174
you feel 4595
you feeling 738
you find 3529
you for 7348
you forget 797
you forgot 710
you found 1563
you from 2058
you fuck 707
you fucking 1765
you gave 1379
you get 16468
you give 3020
you go 12478
you going 7755
you gonna 4795
you got 18755
you gotta 4533
you guys 9146
you had 6301
you happy 812
you have 37158
you haven 3713
you he 787
you hear 6181
you heard 2366
you help 1330
you here 3333
you hit 717
you hold 745
you home 829
you how 1525
you i 5553
you idiot 762
you if 1762
you in 10031
you into 948
you is 1305
you it 1424
you just 10958
you keep 2152
you kidding 858
you kill 956
you killed 1519
you knew 2103
you know 88202
you later 2551
you leave 1824
you left 1421
you let 2420
you lied 808
you like 12517
you listen 1068
you little 1337
you live 1699
you ll 28256
you look 7335
you looking 1479
you lose 969
you lost 1113
you love 3192
you made 2464
you make 3537
you man 1423
you may 3805
you mean 13647
you meet 715
you might 4482
you mind 2500
you miss 1101
you mr 1457
you must 9556
you mustn 706
you my 2424
you need 8475
you never 4581
you no 780
you not 2810
you now 1938
you of 783
you off 1018
you ok 1448
you okay 3184
you on 3316
you one 1631
you only 1256
you or 1285
you ought 914
you out 3638
you owe 1108
you pay 883
you people 957
you play 845
you please 2106
you promised 926
you put 2781
you re 150871
you read 1634
you ready 1717
you realize 960
you really 5588
you remember 3533
you right 1494
you run 959
you said 8263
you saw 2235
you say 11183
you saying 1871
you scared 880
you see 17074
you seem 1287
you seen 2175
you should 10231
you shouldn 1814
you sir 2785
you sit 829
you so 4193
you some 1927
you something 3901
you son 1225
you speak 948
you start 1147
you stay 2162
you still 3473
you stop 1264
you sure 5270
you take 5286
you talk 1859
you talking 4562
you tell 6746
you that 4988
you the 6628
you then 826
you there 1870
you think 30623
you thinking 839
you this 2714
you thought 1367
you to 26499
you told 2451
you tomorrow 1259
you too 4559
you took 1453
you try 1503
you trying 1302
you turn 1070
you two 4051
you understand 4693
you up 4118
you use 1115
you used 884
you ve 30194
you very 2424
you wait 906
you waiting 816
you walk 787
you wanna 5758
you want 34688
you wanted 2803
you was 870
you watch 834
you we 753
you went 1557
you were 25033
you weren 1974
you what 3538
you when 1218
you who 1208
you will 10975
you wish 1349
you with 3423
you won 5632
you work 1290
you worry 781
you would 4687
you wouldn 3033
you you 4207
you your 907
young lady 811
young man 1591
your ass 2733
your back 1044
your best 901
your body 804
your brother 1956
your business 1122
your car 1345
your clothes 724
your dad 1751
your daughter 1623
your eyes 3125
your face 2078
your family 1562
your father 5895
your fault 1336
your feet 807
your first 1357
your friend 2514
your friends 1548
your fucking 1482
your gun 791
your hair 971
your hand 1909
your hands 3113
your head 3933
your heart 2239
your help 1608
your highness 968
your honor 936
your house 1060
your husband 2122
your job 1169
your last 767
your life 4925
your little 1131
your love 816
your majesty 2682
your men 917
your mind 3044
your mom 1241
your money 1401
your mother 4861
your mouth 1593
your name 4357
your new 962
your nose 704
your old 916
your own 5007
your pardon 942
your parents 1249
your people 1367
your place 851
your problem 1059
your room 851
your sister 1299
your son 2133
your time 1859
your turn 745
your voice 726
your way 1807
your wife 2993
your work 1152
yourself a 1061
"""

    // MARK: - Pattern 1: que-subjunctive swap

    /// folded form -> (preterite surface, subjunctive surface)
    static let twinPairs: [String: (pret: String, subj: String)] = {
        var m: [String: (pret: String, subj: String)] = [:]
        for line in twinRaw.split(separator: "\n") {
            let p = line.split(separator: " ")
            if p.count == 2 {
                m[foldKey(String(p[0]))] =
                    (pret: String(p[0]), subj: String(p[1]))
            }
        }
        return m
    }()

    private static let twinRaw = """
abandoné abandone
ablandé ablande
abofeteé abofetee
abordé aborde
aborté aborte
abroché abroche
abusé abuse
acabé acabe
acaricié acaricie
accioné accione
aceleré acelere
acepté acepte
acerté acerte
aclaré aclare
acomodé acomode
acompañé acompañe
aconsejé aconseje
acoplé acople
acordé acorde
acostumbré acostumbre
acosté acoste
acosé acose
activé active
actúé actúe
acumulé acumule
acusé acuse
adapté adapte
adelanté adelante
adiviné adivine
administré administre
admiré admire
adopté adopte
adoré adore
afecté afecte
afeité afeite
aferré aferre
afirmé afirme
aflojé afloje
afronté afronte
agaché agache
agarré agarre
agité agite
agobié agobie
agoté agote
agradé agrade
aguanté aguante
aguardé aguarde
ahorré ahorre
ahuyenté ahuyente
aislé aisle
ajusté ajuste
alabé alabe
alarmé alarme
alcanzé alcanze
alegré alegre
alejé aleje
alenté alente
alerté alerte
alimenté alimente
alineé alinee
alisté aliste
alisé alise
alivié alivie
alojé aloje
alquilé alquile
alterné alterne
alteré altere
alté alte
aluciné alucine
alumbré alumbre
amané amane
amarré amarre
amasé amase
amplíé amplíe
andé ande
animé anime
anoté anote
anticipé anticipe
anulé anule
anuncié anuncie
aparenté aparente
aparté aparte
apañé apañe
apesté apeste
aplacé aplace
aplasté aplaste
aporté aporte
aposté aposte
apoyé apoye
aprecié aprecie
apresuré apresure
apreté aprete
aprobé aprobe
aproveché aproveche
aproximé aproxime
apunté apunte
apuré apure
apuñalé apuñale
apúntalé apúntale
arañé arañe
archivé archive
armé arme
arrastré arrastre
arrasé arrase
arrebaté arrebate
arreglé arregle
arresté arreste
arribé arribe
arrodillé arrodille
arrojé arroje
arropé arrope
arruiné arruine
asalté asalte
aseguré asegure
asesiné asesine
asesoré asesore
asfixié asfixie
asigné asigne
asocié asocie
asombré asombre
asomé asome
aspiré aspire
asusté asuste
atenté atente
atormenté atormente
atraganté atragante
atrapé atrape
atrasé atrase
atravesé atravese
atropellé atropelle
audicioné audicione
aumenté aumente
averigüé averigüe
avisé avise
ayudé ayude
azoté azote
babé babe
bailé baile
bajé baje
balanceé balancee
bané bane
basté baste
basé base
bazé baze
bebé bebe
beneficié beneficie
besé bese
bloqueé bloquee
bombardeé bombardee
bordé borde
borré borre
boté bote
brillé brille
brindé brinde
brié brie
bromeé bromee
broté brote
burlé burle
cabreé cabree
cagé cage
calculé calcule
calenté calente
calibré calibre
callé calle
calmé calme
calé cale
cambié cambie
caminé camine
cancelé cancele
cansé canse
canté cante
capturé capture
capté capte
casé case
caté cate
causé cause
cavé cave
cedé cede
cegé cege
centré centre
cené cene
cepillé cepille
cerré cerre
cesé cese
charlé charle
chasqueé chasquee
chequeé chequee
chillé chille
chisté chiste
chupé chupe
chuté chute
circulé circule
cité cite
clavé clave
cloné clone
cobré cobre
cociné cocine
colaboré colabore
colapsé colapse
collé colle
colmé colme
colé cole
combiné combine
comenté comente
comenzé comenze
comparé compare
compensé compense
complementé complemente
completé complete
comporté comporte
comprobé comprobe
compré compre
concentré concentre
concerté concerte
concordé concorde
concreté concrete
condené condene
conecté conecte
confesé confese
confirmé confirme
conformé conforme
confronté confronte
confíé confíe
congelé congele
conquisté conquiste
conservé conserve
consideré considere
consté conste
consulté consulte
consumé consume
contacté contacte
contagié contagie
contaminé contamine
contemplé contemple
contenté contente
contesté conteste
continúé continúe
contrasté contraste
contraté contrate
controlé controle
conté conte
conversé converse
cooperé coopere
coordiné coordine
copié copie
coqueteé coquetee
corroboré corrobore
cortejé corteje
corté corte
costé coste
cotejé coteje
cremé creme
creé cree
crié crie
cuadré cuadre
cuestioné cuestione
cuidé cuide
culpé culpe
cultivé cultive
cursé curse
curé cure
célebré célebre
cómplicé cómplice
daké dake
damé dame
dané dane
deambulé deambule
debilité debilite
decepcioné decepcione
declaré declare
decoré decore
deformé deforme
defraudé defraude
dejé deje
delaté delate
deleité deleite
deletreé deletree
demandé demande
demoré demore
demostré demostre
denuncié denuncie
depilé depile
deporté deporte
deposité deposite
derramé derrame
derrapé derrape
derribé derribe
derroché derroche
derroté derrote
derrumbé derrumbe
desactivé desactive
desafíé desafíe
desalojé desaloje
desangré desangre
desanimé desanime
desarmé desarme
desarrollé desarrolle
desaté desate
desayuné desayune
desbordé desborde
descansé descanse
descarté descarte
descifré descifre
desconecté desconecte
desconfíé desconfíe
descongelé descongele
descuidé descuide
deseché deseche
desempaté desempate
desenfundé desenfunde
desenterré desenterre
deserté deserte
desesperé desespere
desestimé desestime
deseé desee
desfilé desfile
desgarré desgarre
desgasté desgaste
deshonré deshonre
designé designe
desilusioné desilusione
desintegré desintegre
desmayé desmaye
desmonté desmonte
desmoroné desmorone
desnudé desnude
desocupé desocupe
desové desove
despaché despache
despejé despeje
desperdicié desperdicie
desperté desperte
despisté despiste
desprecié desprecie
desquité desquite
destapé destape
desvíé desvíe
detallé detalle
detecté detecte
determiné determine
detesté deteste
detoné detone
devoré devore
dibujé dibuje
dicté dicte
disculpé disculpe
diseñé diseñe
disfruté disfrute
disgusté disguste
disimulé disimule
disipé disipe
disparé dispare
dispensé dispense
dispersé disperse
divorcié divorcie
doblé doble
dolé dole
dominé domine
domé dome
doné done
doté dote
duché duche
dudé dude
duré dure
dé de
eché eche
eclipsé eclipse
edgé edge
edité edite
efectúé efectúe
einé eine
ejecuté ejecute
elaboré elabore
elevé eleve
eliminé elimine
emborraché emborrache
emocioné emocione
empalmé empalme
empapé empape
empaté empate
empeoré empeore
empezé empeze
empeñé empeñe
empleé emplee
empujé empuje
empuñé empuñe
enamoré enamore
encajé encaje
encanté encante
encerré encerre
enchufé enchufe
encomendé encomende
encontré encontre
encuadré encuadre
enfadé enfade
enfermé enferme
enfrenté enfrente
enfríé enfríe
enganché enganche
engañé engañe
engordé engorde
enlisté enliste
enojé enoje
enredé enrede
enrollé enrolle
ensamblé ensamble
ensayé ensaye
enseñé enseñe
ensucié ensucie
enterré enterre
enteré entere
entrené entrene
entrevisté entreviste
entré entre
entusiasmé entusiasme
envenené envenene
envidié envidie
envié envie
erré erre
escalé escale
escaneé escanee
escapé escape
escolté escolte
escuché escuche
espabilé espabile
espanté espante
especulé especule
esperé espere
esposé espose
espíé espíe
esquivé esquive
estacioné estacione
estafé estafe
estallé estalle
estimulé estimule
estimé estime
estiré estire
estorbé estorbe
estornudé estornude
estrangulé estrangule
estreché estreche
estrellé estrelle
estrené estrene
estresé estrese
estropeé estropee
estudié estudie
esté este
evacué evacue
evalúé evalúe
evaporé evapore
evité evite
evolucioné evolucione
exageré exagere
examiné examine
excité excite
excusé excuse
exhalé exhale
experimenté experimente
expiré expire
exploré explore
exploté explote
expresé exprese
expulsé expulse
extrañé extrañe
fabricé fabrice
facilité facilite
fallé falle
falté falte
fastidié fastidie
felicité felicite
figuré figure
fijé fije
filmé filme
filtré filtre
financié financie
firmé firme
floté flote
follé folle
forjé forje
formulé formule
formé forme
fotografié fotografie
fracasé fracase
fracturé fracture
frecuenté frecuente
frené frene
froté frote
frégé frége
fríé fríe
fumé fume
funcioné funcione
fundé funde
fué fue
galopé galope
gané gane
gasté gaste
generé genere
giré gire
golpeé golpee
googleé googlee
goteé gotee
grabé grabe
gradué gradue
gravé grave
grité grite
guardé guarde
guisé guise
gusté guste
guíé guíe
hablé hable
hackeé hackee
hadé hade
hallé halle
halé hale
hamé hame
harté harte
heché heche
heredé herede
hinché hinche
honré honre
horneé hornee
humillé humille
husmeé husmee
ideé idee
ignoré ignore
igualé iguale
iluminé ilumine
ilustré ilustre
imaginé imagine
imité imite
impacté impacte
implanté implante
imploré implore
importé importe
impresioné impresione
improvisé improvise
impulsé impulse
incendié incendie
incité incite
incliné incline
incomodé incomode
incorporé incorpore
incrementé incremente
incriminé incrimine
infecté infecte
infiltré infiltre
inflé infle
informé informe
ingresé ingrese
inhalé inhale
inicié inicie
inquieté inquiete
inserté inserte
insinué insinue
inspeccioné inspeccione
inspiré inspire
instalé instale
insulté insulte
intenté intente
intercambié intercambie
intercepté intercepte
interesé interese
intimidé intimide
intérpreté intérprete
inundé inunde
inventé invente
invité invite
involucré involucre
inyecté inyecte
irrité irrite
jaffé jaffe
jalé jale
jubilé jubile
junté junte
juré jure
ladré ladre
lamenté lamente
lamé lame
largé large
lastimé lastime
lavé lave
levanté levante
levé leve
liberté liberte
liberé libere
libré libre
lideré lidere
lidié lidie
limpié limpie
limé lime
liquidé liquide
llamé llame
llegué llegue
llegé llege
llené llene
llevé lleve
lloré llore
logré logre
logé loge
luché luche
luné lune
lustré lustre
límité límite
maduré madure
malgasté malgaste
malinterpreté malinterprete
maltraté maltrate
mamé mame
manché manche
mandé mande
manejé maneje
manifesté manifeste
manipulé manipule
maquillé maquille
marchité marchite
marché marche
marcé marce
mareé maree
mariné marine
masacré masacre
masturbé masturbe
maté mate
medité medite
mejoré mejore
mencioné mencione
menosprecié menosprecie
mezclé mezcle
millé mille
mimé mime
miné mine
miré mire
moderé modere
mojé moje
molesté moleste
molé mole
monté monte
moré more
mostré mostre
motivé motive
mudé mude
multé multe
muté mute
míramé mírame
nacé nace
nadé nade
nassé nasse
necesité necesite
negocié negocie
nevé neve
nombré nombre
nominé nomine
nomé nome
noqueé noquee
noté note
nublé nuble
obré obre
observé observe
oculté oculte
ocupé ocupe
odié odie
olivé olive
olvidé olvide
operé opere
opiné opine
opté opte
ordené ordene
orienté oriente
oriné orine
pagé page
pajé paje
palmé palme
parpadeé parpadee
participé participe
paré pare
paseé pasee
pasé pase
patenté patente
pateé patee
patrociné patrocine
peiné peine
peleé pelee
pelé pele
penetré penetre
pensé pense
pené pene
perdoné perdone
perduré perdure
perfeccioné perfeccione
perforé perfore
perturbé perturbe
pesé pese
peté pete
pillé pille
piloté pilote
pinché pinche
pinté pinte
piné pine
pirateé piratee
pisoteé pisotee
pisé pise
pité pite
planché planche
planeé planee
planteé plantee
planté plante
podé pode
polé pole
porqué porque
porté porte
postulé postule
posé pose
poté pote
practicé practice
precipité precipite
precisé precise
predicé predice
pregunté pregunte
preocupé preocupe
preparé prepare
presencié presencie
presenté presente
preservé preserve
presioné presione
presté preste
privé prive
probé probe
procesé procese
proclamé proclame
procuré procure
programé programe
progresé progrese
pronuncié pronuncie
proporcioné proporcione
prosperé prospere
protesté proteste
prové prove
proyecté proyecte
pujé puje
pulsé pulse
quebranté quebrante
quebré quebre
quedé quede
quejé queje
quemé queme
quité quite
qué que
rajé raje
rapé rape
raspé raspe
rastreé rastree
rayé raye
razoné razone
reaccioné reaccione
reajusté reajuste
realizé realize
reanudé reanude
rearmé rearme
rebajé rebaje
rebobiné rebobine
reboté rebote
recapacité recapacite
receté recete
recité recite
reclamé reclame
recluté reclute
recobré recobre
recolecté recolecte
recomendé recomende
recompensé recompense
reconforté reconforte
reconsideré reconsidere
recordé recorde
recorté recorte
recosté recoste
recuperé recupere
redacté redacte
redoblé redoble
reflejé refleje
reflexioné reflexione
regalé regale
regañé regañe
registré registre
regresé regrese
rehusé rehuse
reinicié reinicie
reiné reine
relacioné relacione
relajé relaje
relevé releve
rellené rellene
rematé remate
remé reme
renombré renombre
renové renove
renté rente
renuncié renuncie
reparé repare
repasé repase
reporté reporte
reposé repose
representé represente
reprobé reprobe
reproché reproche
reprogramé reprograme
resalté resalte
resbalé resbale
rescaté rescate
reservé reserve
resfríé resfríe
respaldé respalde
respeté respete
respiré respire
restauré restaure
resté reste
resucité resucite
resulté resulte
retiré retire
retomé retome
retorné retorne
retracté retracte
retrasé retrase
reté rete
revelé revele
reventé revente
revisé revise
rimé rime
robé robe
rocié rocie
rodeé rodee
rodé rode
rondé ronde
saboteé sabotee
safé safe
sagé sage
salté salte
saludé salude
salvé salve
salé sale
samé same
sangré sangre
sané sane
secuestré secuestre
sedé sede
seleccioné seleccione
sellé selle
sembré sembre
senté sente
separé separe
sermoneé sermonee
señalé señale
shamé shame
shiné shine
silbé silbe
simulé simule
sité site
sitúé sitúe
soborné soborne
sobrepasé sobrepase
sobré sobre
sobé sobe
solicité solicite
solté solte
solucioné solucione
solventé solvente
solé sole
sonrojé sonroje
soplé sople
soporté soporte
sospeché sospeche
soñé soñe
speé spee
subestimé subestime
sudé sude
sugé suge
suicidé suicide
sujeté sujete
suministré suministre
sumé sume
supervisé supervise
superé supere
susurré susurre
sé se
taché tache
tallé talle
talé tale
tamé tame
tapé tape
tardé tarde
tartamudeé tartamudee
tatué tatue
telefoneé telefonee
telegrafié telegrafie
teletransporté teletransporte
telé tele
templé temple
tensé tense
tené tene
terminé termine
timé time
tiré tire
toleré tolere
tomé tome
topé tope
torné torne
torturé torture
trabajé trabaje
trabé trabe
traicioné traicione
tramé trame
transformé transforme
transplanté transplante
transporté transporte
trasladé traslade
traspasé traspase
trasplanté trasplante
traté trate
trepé trepe
triunfé triunfe
troté trote
trámité trámite
tumbé tumbe
té te
vacilé vacile
vacíé vacíe
valoré valore
velé vele
vendé vende
veté vete
viajé viaje
vibré vibre
vidé vide
vigilé vigile
villé ville
vinculé vincule
violé viole
viré vire
visité visite
visualizé visualize
volteé voltee
volé vole
vomité vomite
voté vote
zarpé zarpe
ésté éste
índicé índice
"""

    /// The 71 volition verbs + subjunctive forms that open
    /// the subjunctive frame when one stands before the
    /// last "que" (folded forms — the context tokens they
    /// are compared against are folded too).
    static let patternTriggers: Set<String> = foldedSet(triggersRaw)

    /// ayer / anoche / anteayer — the past frame.
    static let patternPastMarkers: Set<String> = foldedSet(pastMarkersRaw)

    // MARK: - Pattern 2: feminine-plural agreement

    /// The 55 hand-reviewed feminine adjectives, folded.
    static let patternAdjFemFolds: Set<String> = foldedSet(adjFemRaw)

    static let patternPluralDet: Set<String> = foldedSet(pluralDetRaw)
    static let patternNeutralDet: Set<String> = foldedSet(neutralDetRaw)
    static let patternMascDet: Set<String> = foldedSet(mascDetRaw)
    static let patternSingularDet: Set<String> = foldedSet(singularDetRaw)

    // MARK: - v0.50i: the EN-twin class (Corrector Lab Phase 4)

    /// folded form -> its accented ES twin surface: the
    /// 530 folded forms that are THEMSELVES English
    /// dictionary words with exactly one Spanish surface,
    /// that surface accented, twin rank <= 30.000
    /// (LABLOG entry #16; engine_v2._build_twin_class is
    /// the rule, this table is its output shipped as
    /// DATA: version -> versión, ingles -> inglés,
    /// frances -> francés, cafe -> café). Two readers:
    /// the scrambled-twin stage in autoFixDetailed and
    /// pattern 4 (determiner-twin) in patternContextFix.
    static let twinClass: [String: String] = {
        var m: [String: String] = [:]
        for line in twinClassRaw.split(separator: "\n") {
            let p = line.split(separator: " ")
            if p.count == 2 {
                m[foldKey(String(p[0]))] = String(p[1])
            }
        }
        return m
    }()

    /// Pattern 4's gate: the 26 Spanish determiners of
    /// LABLOG entry #16 — 20 articles + demonstratives,
    /// 6 possessives — folded, like the context tokens
    /// they are compared against.
    static let twinDeterminers: Set<String> = foldedSet(twinDetRaw)

    private static let twinClassRaw = """
aca acá
acne acné
adan adán
adios adiós
africa áfrica
aguila águila
agustin agustín
aja ajá
alamo álamo
album álbum
alcantara alcántara
alegria alegría
alejo alejó
algebra álgebra
alla allá
alli allí
alo aló
altero alteró
alvarez álvarez
amare amaré
ambar ámbar
ame amé
amen amén
america américa
andale ándale
andres andrés
andromeda andrómeda
angel ángel
angeles ángeles
angelica angélica
anibal aníbal
animate anímate
animo ánimo
apostol apóstol
aqua aquã
aragon aragón
area área
areas áreas
ascension ascensión
atencion atención
ato ató
aversion aversión
avion avión
bahia bahía
balon balón
balsamo bálsamo
bana baña
bano baño
baron barón
belen belén
berlin berlín
besame bésame
beyonce beyoncé
biceps bíceps
bufalo búfalo
bunker búnker
cabana cabaña
cabanas cabañas
cabron cabrón
cadaver cadáver
cafe café
cafes cafés
cafeteria cafetería
cai caí
caiman caimán
cajon cajón
callate cállate
calmate cálmate
camara cámara
canada canadá
cancer cáncer
cano caño
canon cañón
cantara cantará
cantare cantaré
capitan capitán
capo capó
carbon carbón
carton cartón
cascara cáscara
cayo cayó
cerro cerró
cesar césar
chaman chamán
charlatan charlatán
chavez chávez
choco chocó
cliche cliché
cliches clichés
climax clímax
clinica clínica
clitoris clítoris
colo coló
colon colón
combustion combustión
comic cómic
comics cómics
companero compañero
companeros compañeros
complexion complexión
concentrate concéntrate
concepcion concepción
conclusion conclusión
condon condón
confusion confusión
considerate considérate
construire construiré
consul cónsul
conte conté
continue continúe
contusion contusión
conversion conversión
convulsion convulsión
coran corán
corazon corazón
cordon cordón
corse corsé
crater cráter
cristobal cristóbal
cucu cucú
curriculum currículum
danar dañar
danes danés
dano daño
dara dará
daran darán
dare daré
daria daría
darian darían
debi debí
decima décima
decision decisión
deficit déficit
dejame déjame
dias días
diaz díaz
digestion digestión
dimension dimensión
dire diré
dispersion dispersión
diversion diversión
division división
domino dominó
dono donó
dracula drácula
dragon dragón
drogo drogó
dublin dublín
duo dúo
eden edén
electronica electrónica
elite élite
envies envíes
erase érase
erotica erótica
escorpion escorpión
espana españa
espanol español
espiritu espíritu
estes estés
etcetera etcétera
evasion evasión
excursion excursión
exotica exótica
expansion expansión
explosion explosión
expulsion expulsión
extension extensión
fantasia fantasía
fantastico fantástico
fatima fátima
femur fémur
fenix fénix
fermin fermín
fernandez fernández
fia fía
fio fío
formula fórmula
frances francés
francois françois
francoise françoise
fuhrer führer
fusion fusión
galactica galáctica
galan galán
galapagos galápagos
gangster gángster
gangsters gángsters
garcia garcía
geminis géminis
genesis génesis
genova génova
geronimo gerónimo
gigolo gigoló
gomez gómez
gonzalez gonzález
grune gruñe
guantanamo guantánamo
guardian guardián
guia guía
guru gurú
habitat hábitat
haiti haití
halcon halcón
halle hallé
hallo halló
hamster hámster
hara hará
haran harán
hare haré
haria haría
harte harté
hector héctor
hercules hércules
hernan hernán
hernandez hernández
heroes héroes
hindu hindú
hui huí
huron hurón
imagine imaginé
iman imán
imbeciles imbéciles
incision incisión
incognito incógnito
incursion incursión
indices índices
indigestion indigestión
ines inés
infusion infusión
ingles inglés
intrusion intrusión
invasion invasión
inversion inversión
invite invité
ique iqué
iran irán
irani iraní
iras irás
ire iré
iria iría
israeli israelí
jamon jamón
jardin jardín
jazmin jazmín
jesus jesús
joao joão
joaquin joaquín
jodi jodí
jose josé
juarez juárez
jupiter júpiter
jure juré
laser láser
latex látex
latigo látigo
latin latín
lave lavé
lazaro lázaro
legion legión
lei leí
leia leía
leon león
lesion lesión
libano líbano
libero liberó
limite límite
limon limón
linea línea
lio lío
liston listón
lopez lópez
lucho luchó
lucia lucía
magica mágica
magnifico magnífico
malibu malibú
mamas mamás
mamon mamón
mandarin mandarín
mani maní
mania manía
mansion mansión
marchese márchese
maria maría
maricon maricón
marques marqués
marron marrón
martinez martínez
mascara máscara
matala mátala
mate maté
mato mató
maxima máxima
maximo máximo
medico médico
medium médium
melon melón
memorandum memorándum
menton mentón
menu menú
menus menús
merlin merlín
meti metí
metropolis metrópolis
mexico méxico
mia mía
milan milán
millon millón
miron mirón
moises moisés
monaco mónaco
monica mónica
moreton moretón
mori morí
moria moría
mormon mormón
mostro mostró
mudo mudó
multiple múltiple
multiples múltiples
murcielago murciélago
musica música
naci nací
napoleon napoleón
nectar néctar
nemesis némesis
neon neón
neron nerón
niagara niágara
nicolas nicolás
noe noé
note noté
numero número
nuno nuño
oi oí
oid oíd
oiran oirán
ois oís
oli olí
olia olía
omnibus ómnibus
opera ópera
opinion opinión
oracion oración
orion orión
oyo oyó
pacifica pacífica
pagina página
pais país
pakistan pakistán
pakistani pakistaní
panama panamá
pancreas páncreas
paraiso paraíso
paramo páramo
paris parís
pate paté
patron patrón
pedi pedí
pele pelé
peloton pelotón
penelope penélope
peninsula península
pense pensé
pension pensión
peon peón
perdon perdón
perez pérez
persuasion persuasión
peru perú
perversion perversión
pinata piñata
pio pío
pipi pipí
pizzeria pizzería
plante planté
platon platón
pluton plutón
poker póker
policia policía
politico político
politicos políticos
popo popó
porto portó
porton portón
poseidon poseidón
poster póster
precision precisión
presto prestó
principe príncipe
probe probé
propulsion propulsión
prospero próspero
provision provisión
proxima próxima
proximo próximo
pure puré
qua quã
queria quería
quito quitó
ramirez ramírez
ramon ramón
rapido rápido
raton ratón
raul raúl
record récord
regale regalé
regimen régimen
region región
rei reí
religion religión
rene rené
replica réplica
reserve reservé
reunion reunión
revise revisé
revision revisión
revolucion revolución
revolver revólver
ria ría
rian rían
rias rías
rie ríe
rien ríen
ries ríes
rina riña
rincon rincón
rio río
rios ríos
robe robé
rocio rocío
rodriguez rodríguez
rogo rogó
rogue rogué
rubi rubí
rubies rubíes
sabian sabían
sabra sabrá
sabre sabré
saigon saigón
sali salí
salis salís
salmon salmón
salome salomé
salomon salomón
salon salón
sanchez sánchez
sandwich sándwich
sandwiches sándwiches
sanson sansón
satan satán
satanas satanás
satur sátur
sedan sedán
senoras señoras
senores señores
senorita señorita
senoritas señoritas
sento sentó
sera será
seras serás
sere seré
sermon sermón
seul seúl
sientate siéntate
simpatico simpático
socrates sócrates
sofa sofá
sofia sofía
sone soñé
subete súbete
sudan sudán
sultan sultán
super súper
superheroes superhéroes
supervision supervisión
suspension suspensión
tabu tabú
tahiti tahití
taiwan taiwán
taliban talibán
talisman talismán
talon talón
tampon tampón
tarzan tarzán
teheran teherán
telefono teléfono
television televisión
tension tensión
tia tía
tibet tíbet
tiburon tiburón
timon timón
tio tío
titan titán
touche touché
traian traían
transfusion transfusión
trio trío
turin turín
ultima última
ultimatum ultimátum
ultimo último
uni uní
unico único
union unión
utero útero
utopia utopía
valentin valentín
vamonos vámonos
varon varón
vater váter
veni vení
vera verá
vere veré
veronica verónica
version versión
vertebra vértebra
vertigo vértigo
via vía
vibora víbora
violin violín
vision visión
vivi viví
vivia vivía
voila voilà
volare volaré
vole volé
ze zé
"""

    private static let twinDetRaw = """
el
la
los
las
un
una
unos
unas
este
esta
estos
estas
ese
esa
esos
esas
aquel
aquella
aquellos
aquellas
mi
mis
tu
tus
su
sus
"""

    // MARK: - Parsing helpers

    private static func foldKey(_ s: String) -> String {
        s.lowercased().folding(options: .diacriticInsensitive, locale: nil)
    }

    private static func foldedSet(_ raw: String) -> Set<String> {
        Set(raw.split(separator: "\n").map { foldKey(String($0)) })
    }

    private static let triggersRaw = """
desea
deseais
deseamos
desean
deseas
deseo
espera
esperais
esperamos
esperan
esperas
espero
haga
hagais
hagamos
hagan
hagas
haya
hayais
hayamos
hayan
hayas
necesita
necesitais
necesitamos
necesitan
necesitas
necesito
ojala
pedimos
pedis
pide
piden
pides
pido
podais
podamos
pueda
puedan
puedas
querais
queramos
quereis
queremos
quiera
quieran
quieras
quiere
quieren
quieres
quiero
sea
seais
seamos
sean
seas
sepa
sepais
sepamos
sepan
sepas
tenga
tengais
tengamos
tengan
tengas
vaya
vayais
vayamos
vayan
vayas
"""
    private static let pastMarkersRaw = """
anoche
anteayer
ayer
"""
    private static let adjFemRaw = """
alta
amarilla
baja
blanca
bonita
buena
básica
cercana
cierta
clara
clásica
completa
contenta
corta
distinta
entera
extraña
fea
fría
larga
lejana
lenta
ligera
limpia
mala
misma
morena
máxima
mínima
negra
nueva
oscura
pequeña
perfecta
primera
próxima
pública
redonda
roja
rubia
rápida
seca
segunda
segura
sincera
sola
sucia
temprana
tercera
tranquila
típica
verdadera
vieja
última
única
"""
    private static let pluralDetRaw = """
algunas
ambas
aquellas
ciertas
esas
estas
las
muchas
nuestras
pocas
todas
unas
varias
vuestras
"""
    private static let neutralDetRaw = """
mis
sus
tus
"""
    private static let mascDetRaw = """
ambos
aquellos
ciertos
esos
estos
los
nuestros
todos
unos
vuestros
"""
    private static let singularDetRaw = """
aquella
cierta
esa
esta
la
mi
nuestra
su
toda
tu
una
vuestra
"""
}
