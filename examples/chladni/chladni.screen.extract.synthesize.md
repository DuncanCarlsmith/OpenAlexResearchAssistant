> Written by OpenAlexResearchAssistant 0.3.0.
> Topic: how sand and powder form Chladni figures on vibrating plates
> Input: chladni.screen.extract.jsonl
> Model: anthropic claude-haiku-5-5
> Generated (UTC): 2026-12-20T02:12:14Z
> Records: 142 read, 40 sent to the model, 34 of those with an abstract.
> Reply cut off at the token limit: no.
> An AI model wrote the text below from titles and abstracts. Check each claim against its source.
> The bibliographic data are those of OpenAlex, unchanged, and can be wrong.

# Literature Overview: Sand and Powder Patterns on Vibrating Plates (Chladni Figures)

## Summary

The records describe Chladni figures, in which grains on a vibrating plate collect along quiescent nodal lines, and the related "inverse" patterns, in which fine powders collect at antinodes. Early work attributes the basic figures to Chladni ([Wheatstone, 1833](#ref-36); [Faraday, 1831](#ref-10)). Faraday's explanation of the fine-powder case rests on air currents ([Faraday, 1837](#ref-11)), and later studies test and extend that account with simulations, theory, and liquid and submerged experiments ([Gerner et al., 2011](#ref-14); [Thomas & Squires, 1998](#ref-31); [Latifi et al., 2019](#ref-22); [Vuillermet et al., 2016](#ref-32)). Other records cover the mathematics of plate modes ([Waller, 1938](#ref-33); [Colwell et al., 1940](#ref-6); [Rayleigh, 1911](#ref-25)), experimental and teaching methods ([Jensen, 1955](#ref-18); [Kumar et al., 2020](#ref-21); [Suciu & Karimine, 2024](#ref-29)), and recent work on programmed particle assembly ([Kopitca et al., 2021](#ref-20)). Several records have no abstract, so they are noted by title only.

## Historical Foundations

- Chladni's figures on square and other plates were studied in detail by Wheatstone, who attributes their discovery to Chladni alone and proposes a two-number notation for them ([Wheatstone, 1833](#ref-36); [Wheatstone, 1837](#ref-37)).
- Faraday describes the figures as indicating the quiescent parts of plates, which are the nodal lines ([Faraday, 1831](#ref-10); [Faraday, 1837](#ref-11)).
- Chladni also observed that light shavings from a violin bow collected at the most violently agitated parts of the plate, not at the nodal lines ([Faraday, 1831](#ref-10)).
- Waller examined the complete set of Chladni's figures on circular plates and found that a subsidiary mode with diametral nodes is often combined with a principal figure of nearly identical period ([Waller, 1938](#ref-33)).
- Colwell and coworkers argue that Kirchhoff's circular-plate solution is a special case giving only circles and diameters, and that a generalized solution can compute the more intricate figures found by Chladni ([Colwell et al., 1940](#ref-6)).
- Rayleigh's calculation of Chladni figures for a square plate is recorded, but no abstract is available ([Rayleigh, 1911](#ref-25)).

## Mechanisms for Sand Versus Fine Powder

- Savart found that very fine powder does not settle at the nodal lines as sand does, but forms a cloud that settles over the places of maximum vibration ([Strutt, 1884](#ref-27); [Strutt, 1883](#ref-26)).
- Savart proposed that secondary modes with horizontal parts could let light powders settle; Faraday judged this explanation unsatisfactory ([Faraday, 1837](#ref-11)).
- Faraday attributed the effect to air currents: flow from the nodal lines toward the centres of maximum oscillation, then up and back toward the nodes, forming vortices that carry light particles ([Faraday, 1837](#ref-11)). Strutt traced the same effect to air currents rising from the plate at the points of maximum vibration and falling back at the nodes ([Strutt, 1884](#ref-27)).
- Strutt notes that in a vacuum the phenomena observed by Savart do not occur, and all kinds of powder collect at the nodes ([Strutt, 1884](#ref-27)). Strutt treats the motion as two-dimensional and the fluid as incompressible ([Strutt, 1884](#ref-27)).
- Thomas and Squires report that a heap of fine powder experiences a free-flight interval in which pressure gradients drive powder centrewards, supporting Faraday's proposal ([Thomas & Squires, 1998](#ref-31)).
- Van Gerner and coworkers report that the time-averaged Eulerian air velocity points toward the nodal lines, while the Lagrangian velocity of a tracer moving with the air points toward the antinodes ([Gerner et al., 2011](#ref-14)).
- Van Gerner and coworkers also argue that when plate acceleration does not exceed g, particles roll to the antinodes regardless of size, even without air ([Gerner et al., 2010](#ref-13)).
- Abramian and coworkers describe the grain-formation mechanism as still debated and propose space-dependent diffusion, in which grains gather where diffusivity is low, tested on a vibrating membrane ([Abramian et al., 2025](#ref-1)).
- Arango and Reyes propose a stochastic model in which particle motion is explained by the stochastic stability of equilibrium solutions ([Arango & Reyes, 2015](#ref-3)).
- Andrade and Smith investigate the conditions governing the movement of small particles on a vibrating surface, reporting close agreement between experiment and theory ([Andrade & Smith, 1931](#ref-2)).
- Van Gerner's thesis frames these phenomena as a competition between Stokesian forces (drag, air pressure) and Newtonian forces (collisions, gravity), and uses a hybrid numerical code to study Faraday heaps and regular and inverse Chladni patterns ([Gerner, 2009](#ref-12)).

## Inverse Patterns in Liquids and Submerged Systems

- Latifi and coworkers show experimentally that sub-mm heavy particles on a submerged plate can move toward antinodes, with acoustic radiation force and lateral effective weight dominant at that scale ([Latifi et al., 2019](#ref-22)).
- Vuillermet and coworkers form two-dimensional Chladni patterns of microbeads in liquid. They attribute antinodal gathering to microscale streaming near the plate, combined with reduced gravity from buoyancy ([Vuillermet et al., 2016](#ref-32)). They also report collective rotation of beads for higher modes ([Vuillermet et al., 2016](#ref-32)).
- Lei's numerical study of circular plates in water finds that acoustic radiation forces are crucial for inverse patterns, and that in-plane radiation forces may contribute more than streaming ([Lei, 2017](#ref-23)). Lei also reports that the threshold particle sizes scale linearly with plate radius and fluid viscosity, and inversely with plate thickness ([Lei, 2017](#ref-23)).
- A Russian study of a membrane under a thin water layer reports that grains concentrate both at minimum and at maximum amplitude, and derives a potential for radiation forces on a grain ([Журавлев et al., 2003](#ref-39)).

## Methods, Demonstrations, and Modal Analysis

- Jensen produced Chladni figures by continuous excitation, placing thin metal plates in the sound field of a loudspeaker driven by an audio oscillator and amplifier ([Jensen, 1955](#ref-18)). Waller interprets Jensen's figures as normal modes whose antinodal centres are distorted by the method of excitation ([Waller, 1957](#ref-34)).
- Kumar and coworkers used sand on aluminium plates driven by a mechanical vibrator and sine-wave generator, sweeping frequency, and validated with finite-element modal analysis ([Kumar et al., 2020](#ref-21)).
- Suciu and Karimine measured plate displacement with a laser sensor, identified resonant and anti-resonant modes, and observed transitions between resonant patterns via non-resonant ones ([Suciu & Karimine, 2024](#ref-29)). A later Suciu and coauthors paper links the shape of nodal lines near the edges and excitation point to the excitation frequency ([Suciu et al., 2025](#ref-30)).
- Cortel used two powders to produce two-colour figures in which nodes and antinodes show different colours ([Cortel, 2021](#ref-8)).
- Hansen describes using sand to show standing-wave patterns, and adds a microphone-based phase-mapping method and finite-element animation ([Hansen, 2009](#ref-15)). Isakson describes a demonstration using an air acoustic source ([Isakson, 2010](#ref-17)).
- Neres and coworkers, in Portuguese, present an experimental apparatus and a GeoGebra interface based on square-plate wave-equation solutions, and examine how resonance frequency scales with the inverse square of the side length ([Neres et al., 2024](#ref-24)).
- Brčić compares experimental and MATLAB-simulated figures for square and circular aluminium plates ([Brčić, 2020](#ref-4)).
- Coughlin treats sand patterns as nodes of two-dimensional standing waves and uses an idealized rectangular membrane to predict the patterns ([Coughlin, 2000](#ref-9)). Howard's student work record carries the same abstract text ([Howard, 1997](#ref-16)).
- Comer and coworkers revisit Chladni plates, but no abstract is available ([Comer et al., 2004](#ref-7)). Colwell, Stewart, and Arnett's related plate-figure work is recorded by title only ([Colwell, 1936](#ref-5); [Colwell et al., 1940](#ref-6)).

## Programmable Assembly and Control

- Kopitca and coworkers use time-varying, spatially nonlinear vibration fields on a Chladni plate to assemble up to a hundred submillimetre particles into two-dimensional shapes, iteratively reducing the difference from a target distribution ([Kopitca et al., 2021](#ref-20)). They state that this goes beyond the intrinsic limits of periodic patterning ([Kopitca et al., 2021](#ref-20)).
- Kopitca's autonomous-formation record is listed by title only ([Kopitca, 2020](#ref-19)). Zhou, Hou, and Pei's paper on in-place rotation of particles and time-average vibrational vortices is also listed by title only ([Zhou et al., 2021](#ref-38)).
- Latifi and coworkers also describe controlling single particles and swarms on a submerged plate ([Latifi et al., 2019](#ref-22)).

## Open Questions and Gaps

- Mechanism remains contested. Abramian and coworkers describe the mechanism as still debated ([Abramian et al., 2025](#ref-1)), and the records present several competing accounts: air currents ([Faraday, 1837](#ref-11); [Gerner et al., 2011](#ref-14)), air-independent acceleration effects ([Gerner et al., 2010](#ref-13)), diffusion ([Abramian et al., 2025](#ref-1)), and stochastic stability ([Arango & Reyes, 2015](#ref-3)).
- Whether air-induced transport or radiation forces dominate is not settled across media. Lei's work suggests radiation forces are important in liquids ([Lei, 2017](#ref-23)), while Van Gerner's work emphasizes air currents for light particles in air ([Gerner et al., 2011](#ref-14)).
- Strutt's analysis assumes two-dimensional, incompressible motion ([Strutt, 1884](#ref-27)). The records do not show whether this holds for real three-dimensional plates.
- Several records lack abstracts, including Comer and coworkers ([Comer et al., 2004](#ref-7)), Colwell ([Colwell, 1936](#ref-5)), Wani and coworkers' review ([Wani et al., 2024](#ref-35)), Kopitca's thesis ([Kopitca, 2020](#ref-19)), and Zhou and coworkers ([Zhou et al., 2021](#ref-38)). Their claims cannot be verified from the provided text.
- Some records are duplicate or near-duplicate versions of the same work, including Faraday's 1831 and 1837 papers ([Faraday, 1831](#ref-10); [Faraday, 1837](#ref-11)), Strutt's 1884, 1883, and 2009 versions ([Strutt, 1884](#ref-27); [Strutt, 1883](#ref-26); [Strutt, 2009](#ref-28)), Wheatstone's 1833 and 1837 papers ([Wheatstone, 1833](#ref-36); [Wheatstone, 1837](#ref-37)), and Coughlin and Howard ([Coughlin, 2000](#ref-9); [Howard, 1997](#ref-16)). Citation counts for these should be checked before weighting them.
- The records contain little on the effect of plate material, thickness, and damping beyond the cases noted above ([Suciu & Karimine, 2024](#ref-29); [Suciu et al., 2025](#ref-30); [Lei, 2017](#ref-23)), and no direct comparison across these factors.

## References

- <a id="ref-1"></a>Abramian, A., Protière, S., Lazarus, A., & Devauchelle, O. (2025). Chladni patterns explained by the space-dependent diffusion of bouncing grains. Physical Review Research, 7(3), L032001. [https://doi.org/10.1103/physrevresearch.7.l032001](<https://doi.org/10.1103/physrevresearch.7.l032001>)
- <a id="ref-2"></a>Andrade, E. N. D. C., & Smith, D. H. (1931). The method of formation of sand figures on a vibrating plate. Proceedings of the Physical Society, 43(4), 405-411. [https://doi.org/10.1088/0959-5309/43/4/304](<https://doi.org/10.1088/0959-5309/43/4/304>)
- <a id="ref-3"></a>Arango, J., & Reyes, C. (2015). Stochastic Models for Chladni Figures. Proceedings of the Edinburgh Mathematical Society, 59(2), 287-300. [https://doi.org/10.1017/s0013091515000139](<https://doi.org/10.1017/s0013091515000139>)
- <a id="ref-4"></a>Brčić, P. (2020). Simulacija i mjerenje oblika Chladnijevih figura. [https://openalex.org/W3124346237](<https://openalex.org/W3124346237>)
- <a id="ref-5"></a>Colwell, R. C. (1936). Chladni figures on square plates. Journal of the Franklin Institute, 221(5), 635-652. [https://doi.org/10.1016/s0016-0032(36)91106-7](<https://doi.org/10.1016/s0016-0032(36)91106-7>)
- <a id="ref-6"></a>Colwell, R. C., Stewart, J. K., & Arnett, H. D. (1940). Symmetrical Sand Figures on Circular Plates. The Journal of the Acoustical Society of America, 12(2), 260-265. [https://doi.org/10.1121/1.1916100](<https://doi.org/10.1121/1.1916100>)
- <a id="ref-7"></a>Comer, J. R., Shepard, M., Henriksen, P. N., & Ramsier, R. D. (2004). Chladni plates revisited. American Journal of Physics, 72(10), 1345-1346. [https://doi.org/10.1119/1.1758222](<https://doi.org/10.1119/1.1758222>)
- <a id="ref-8"></a>Cortel, A. (2021). Nodes and Antinodes in Two-Color Chladni Figures. The Physics Teacher, 59(6), 462-463. [https://doi.org/10.1119/10.0006129](<https://doi.org/10.1119/10.0006129>)
- <a id="ref-9"></a>Coughlin, A. M. (2000). Patterns in the Sand: Mathematical Exploration of Chladni Patterns. Journal of Mathematics and Science: Collaborative Explorations, 3(1), 131-146. [https://doi.org/10.25891/yzdp-ns05](<https://doi.org/10.25891/yzdp-ns05>)
- <a id="ref-10"></a>Faraday, M. (1831). XVII. On a peculiar class of acoustical figures; and on certain forms assumed by groups of particles upon vibrating elastic surfaces. Philosophical Transactions of the Royal Society of London, 52(121), 299-340. [https://doi.org/10.1098/rstl.1831.0018](<https://doi.org/10.1098/rstl.1831.0018>)
- <a id="ref-11"></a>Faraday, M. (1837). On a peculiar class of acoustical figures; and on certain forms assumed by groups of particles upon vibrating elastic surfaces. Abstracts of the Papers Printed in the Philosophical Transactions of the Royal Society of London, 49-51. [https://doi.org/10.1098/rspl.1830.0024](<https://doi.org/10.1098/rspl.1830.0024>)
- <a id="ref-12"></a>Gerner, H. J. V. (2009). Newton vs Stokes : competing forces in granular matter. [https://doi.org/10.3990/1.9789036528009](<https://doi.org/10.3990/1.9789036528009>)
- <a id="ref-13"></a>Gerner, H. J. V., Hoef, M. A. V. D., Meer, D. V. D., & Weele, K. V. D. (2010). Inversion of Chladni patterns by tuning the vibrational acceleration. Physical Review E, 82(1), 012301. [https://doi.org/10.1103/physreve.82.012301](<https://doi.org/10.1103/physreve.82.012301>)
- <a id="ref-14"></a>Gerner, H. J. V., Weele, K. V. D., Hoef, M. A. V. D., & Meer, D. V. D. (2011). Air-induced inverse Chladni patterns. Journal of Fluid Mechanics, 689, 203-220. [https://doi.org/10.1017/jfm.2011.411](<https://doi.org/10.1017/jfm.2011.411>)
- <a id="ref-15"></a>Hansen, U. J. (2009). Two-dimensional normal modes: Experiment and finite element analysis. The Journal of the Acoustical Society of America, 125(4_Supplement), 2626. [https://doi.org/10.1121/1.4808760](<https://doi.org/10.1121/1.4808760>)
- <a id="ref-16"></a>Howard, R. D. (1997). Student Work Section. Journal of Mathematics and Science: Collaborative Explorations, 1(1), 131. [https://doi.org/10.25891/fajv-a108](<https://doi.org/10.25891/fajv-a108>)
- <a id="ref-17"></a>Isakson, M. J. (2010). Chlandi pattern demonstration. The Journal of the Acoustical Society of America, 127(3_Supplement), 1910. [https://doi.org/10.1121/1.3384831](<https://doi.org/10.1121/1.3384831>)
- <a id="ref-18"></a>Jensen, H. C. (1955). Production of Chladni Figures on Vibrating Plates Using Continuous Excitation. American Journal of Physics, 23(8), 503-505. [https://doi.org/10.1119/1.1934080](<https://doi.org/10.1119/1.1934080>)
- <a id="ref-19"></a>Kopitca, A. (2020). Autonomous formation of user-specified patterns on a Chladni plate. [https://openalex.org/W3196465377](<https://openalex.org/W3196465377>)
- <a id="ref-20"></a>Kopitca, A., Latifi, K., & Zhou, Q. F. (2021). Programmable assembly of particles on a Chladni plate. Science Advances, 7(39), eabi7716. [https://doi.org/10.1126/sciadv.abi7716](<https://doi.org/10.1126/sciadv.abi7716>)
- <a id="ref-21"></a>Kumar, A., Chary, S. S., & Wani, K. P. (2020). Modal Analysis of Chladni Plate Using Cymatics. SAE Technical Paper Series, 1. [https://doi.org/10.4271/2020-28-0320](<https://doi.org/10.4271/2020-28-0320>)
- <a id="ref-22"></a>Latifi, K., Wijaya, H., & Zhou, Q. F. (2019). Motion of Heavy Particles on a Submerged Chladni Plate. Physical Review Letters, 122(18), 184301. [https://doi.org/10.1103/physrevlett.122.184301](<https://doi.org/10.1103/physrevlett.122.184301>)
- <a id="ref-23"></a>Lei, J. (2017). Formation of inverse Chladni patterns in liquids at microscale: roles of acoustic radiation and streaming-induced drag forces. Microfluidics and Nanofluidics, 21(3), 50. [https://doi.org/10.1007/s10404-017-1888-5](<https://doi.org/10.1007/s10404-017-1888-5>)
- <a id="ref-24"></a>Neres, T. S., Souza, E., & Santa-Helena, E. L. D. (2024). Estudo dos padrões estacionários de Chladni. Revista Brasileira de Ensino de Física, 46, e20230354. [https://doi.org/10.1590/1806-9126-rbef-2023-0354](<https://doi.org/10.1590/1806-9126-rbef-2023-0354>)
- <a id="ref-25"></a>Rayleigh, L. (1911). XXIV. On the calculation of Chladni's figures for a square plate. The London Edinburgh and Dublin Philosophical Magazine and Journal of Science, 22(128), 225-229. [https://doi.org/10.1080/14786440808637121](<https://doi.org/10.1080/14786440808637121>)
- <a id="ref-26"></a>Strutt, J. W. (1883). On the circulation of air observed in kundt’s tubes, and on some allied acoustical problems. Proceedings of the Royal Society of London, 36(228-231), 10-11. [https://doi.org/10.1098/rspl.1883.0075](<https://doi.org/10.1098/rspl.1883.0075>)
- <a id="ref-27"></a>Strutt, J. W. (1884). I. On the circulation of air observed in Kundt’s tubes, and on some allied acoustical problems. Philosophical Transactions of the Royal Society of London, 1-21. [https://doi.org/10.1098/rstl.1884.0002](<https://doi.org/10.1098/rstl.1884.0002>)
- <a id="ref-28"></a>Strutt, J. W. (2009). On the Circulation of Air observed in Kundt's Tubes, and on some Allied Acoustical Problems. Cambridge University Press eBooks, 239-257. [https://doi.org/10.1017/cbo9780511703973.031](<https://doi.org/10.1017/cbo9780511703973.031>)
- <a id="ref-29"></a>Suciu, B., & Karimine, S. (2024). Visualization of Chladni Patterns at Low-Frequency Resonant and Non-Resonant Flexural Modes of Vibration. European Journal of Engineering and Technology Research, 9(3), 25-32. [https://doi.org/10.24018/ejeng.2024.9.3.3165](<https://doi.org/10.24018/ejeng.2024.9.3.3165>)
- <a id="ref-30"></a>Suciu, B., Karimine, S., Yamazumi, N., & Mitsuishi, Y. (2025). On the Wavelength and Frequency of the Actual Chladni Patterns Visualized on Square Plates. European Journal of Engineering and Technology Research, 10(1), 1-14. [https://doi.org/10.24018/ejeng.2025.10.1.3217](<https://doi.org/10.24018/ejeng.2025.10.1.3217>)
- <a id="ref-31"></a>Thomas, B., & Squires, A. M. (1998). Support for Faraday's View of Circulation in a Fine-Powder Chladni Heap. Physical Review Letters, 81(3), 574-577. [https://doi.org/10.1103/physrevlett.81.574](<https://doi.org/10.1103/physrevlett.81.574>)
- <a id="ref-32"></a>Vuillermet, G., Gires, P., Casset, F., & Poulain, C. (2016). Chladni Patterns in a Liquid at Microscale. Physical Review Letters, 116(18), 184501. [https://doi.org/10.1103/physrevlett.116.184501](<https://doi.org/10.1103/physrevlett.116.184501>)
- <a id="ref-33"></a>Waller, M. D. (1938). Vibrations of free circular plates. Part 3: A study of Chladni's original figures. Proceedings of the Physical Society, 50(1), 83-86. [https://doi.org/10.1088/0959-5309/50/1/308](<https://doi.org/10.1088/0959-5309/50/1/308>)
- <a id="ref-34"></a>Waller, M. D. (1957). Interpreting Chladni Figures. American Journal of Physics, 25(3), 157-158. [https://doi.org/10.1119/1.1934385](<https://doi.org/10.1119/1.1934385>)
- <a id="ref-35"></a>Wani, K. P., Khedkar, N. K., Jatti, V. S., & Khedkar, V. N. (2024). Chladni Plate and Chladni Patterns—A Research Review of Theory, Modelling, Simulation and Engineering Applications. Algorithms for intelligent systems, 569-588. [https://doi.org/10.1007/978-981-97-0327-2\_42](<https://doi.org/10.1007/978-981-97-0327-2_42>)
- <a id="ref-36"></a>Wheatstone, C. (1833). XXV. On the figures obtained by strewing sand on vibrating surfaces, commonly called acoustic figures. Philosophical Transactions of the Royal Society of London, 593-633. [https://doi.org/10.1098/rstl.1833.0027](<https://doi.org/10.1098/rstl.1833.0027>)
- <a id="ref-37"></a>Wheatstone, C. (1837). On the figures obtained by strewing sand on vibrating surfaces, commonly called acoustic figures. Abstracts of the Papers Printed in the Philosophical Transactions of the Royal Society of London, 180-181. [https://doi.org/10.1098/rspl.1830.0101](<https://doi.org/10.1098/rspl.1830.0101>)
- <a id="ref-38"></a>Zhou, Z., Hou, Z., & Pei, Y. (2021). In-place rotation of particles and time-average vibrational vortex on a Chladni plate. Extreme Mechanics Letters, 49, 101493. [https://doi.org/10.1016/j.eml.2021.101493](<https://doi.org/10.1016/j.eml.2021.101493>)
- <a id="ref-39"></a>Журавлев, О. А., Комаров, С. Ю., & Molevich, N. E. (2003). Исследования процесса изменения фигур Хладни на колеблющейся мембране с тонким слоем жидкости. Известия Самарского научного центра Российской академии наук, 5(2). [https://openalex.org/W71058461](<https://openalex.org/W71058461>)
