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

    static func seedCount(_ a: String, _ b: String) -> Int {
        seed[a + "\u{1}" + b] ?? 0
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
