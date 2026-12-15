/* TierSwap demo trader — logika demo (papan harga, gas EIP-1559, tiket eksekusi, ringkasan) */
/* Data candle 1 jam & 1 hari disuntik dari Binance saat build; live: RPC publik + data-api.binance.vision
   SUMBER: data pasar ETH/USDT publik Binance - BUKAN hasil ukur penelitian (angka gas/skor penelitian ada di TIERS di bawah) */
/* =========================================================
   DATA RESMI SKRIPSI (jangan diubah)
   ========================================================= */
var TIERS = [
  { id:'A', hex:'#e05a5a', name:'Baseline',     desc:'Tanpa penangkal',
    gas:{deposit:31307, withdraw:9735,  swap:10593},  deploy:413860, sec:0 },
  { id:'B', hex:'#8b93a1', name:'CEI',          desc:'Optimasi statis (CEI, packing)',
    gas:{deposit:31347, withdraw:9705,  swap:10539},  deploy:459158, sec:2 },
  { id:'C', hex:'#3f7f72', name:'EWS-monitor',  desc:'EWS dinamis, 5–6 panggilan eksternal',
    gas:{deposit:122549, withdraw:106450, swap:107388}, deploy:916520, sec:8 },
  { id:'D', hex:'#2fa98b', name:'TSTORE-inline',desc:'EWS inline via EIP-1153 ← kontribusi',
    gas:{deposit:33027, withdraw:12124, swap:13443},  deploy:768336, sec:8 }
];
var OP_LABEL = { deposit:'Deposit', swap:'Swap', withdraw:'Withdraw' };
var SEC_MAX = 8;
var SLIP = 0.003;                 /* slippage 0,30% — sama untuk semua tier */
var TF_LIMIT = { '1m':120, '5m':168, '15m':192, '1h':168, '4h':180, '1d':180 };

/* candle tersimpan (fallback offline) — diinjek dari data Binance vision */
var EMB = { '1h': [[1795233600000,1572.28,1574.21,1538.00,1561.11,72525],[1795237200000,1561.12,1575.34,1558.36,1562.12,31789],[1795240800000,1562.18,1657.19,1544.96,1640.53,77637],[1795244400000,1640.53,1646.17,1626.07,1630.93,42148],[1795248000000,1630.94,1637.03,1618.00,1628.32,29567],[1795251600000,1628.32,1643.24,1627.06,1639.08,25175],[1795255200000,1639.08,1648.13,1635.00,1640.86,19186],[1795258800000,1640.85,1672.05,1639.05,1652.66,29575],[1795262400000,1652.67,1678.57,1650.12,1663.72,20436],[1795266000000,1663.73,1716.58,1662.27,1701.77,47007],[1795269600000,1701.76,1713.00,1683.94,1691.05,27324],[1795273200000,1691.05,1697.64,1673.80,1684.62,18500],[1795276800000,1684.61,1688.17,1677.09,1683.94,11035],[1795280400000,1683.95,1689.01,1678.14,1682.00,8657],[1795284000000,1682.00,1686.53,1680.42,1682.93,6367],[1795287600000,1682.93,1691.11,1681.47,1687.34,9167],[1795291200000,1687.33,1688.80,1684.35,1686.64,6970],[1795294800000,1686.64,1689.83,1684.08,1688.69,6349],[1795298400000,1688.69,1688.70,1679.51,1680.98,6689],[1795302000000,1680.99,1686.96,1675.40,1685.63,7024],[1795305600000,1685.62,1687.13,1682.81,1684.50,3821],[1795309200000,1684.49,1690.01,1683.12,1686.44,7124],[1795312800000,1686.44,1688.43,1667.96,1672.28,12821],[1795316400000,1672.28,1674.39,1654.38,1661.48,11696],[1795320000000,1661.48,1671.51,1659.47,1664.29,6889],[1795323600000,1664.28,1665.31,1648.35,1657.18,13412],[1795327200000,1657.18,1666.25,1657.18,1663.32,6582],[1795330800000,1663.30,1668.52,1659.10,1666.35,5678],[1795334400000,1666.35,1699.14,1665.93,1687.33,16793],[1795338000000,1687.33,1723.88,1683.34,1717.19,21392],[1795341600000,1717.32,1718.95,1706.24,1709.50,9987],[1795345200000,1709.50,1712.93,1707.00,1708.46,6667],[1795348800000,1708.46,1732.52,1695.76,1707.32,22953],[1795352400000,1707.33,1710.24,1696.48,1703.19,8011],[1795356000000,1703.20,1716.81,1702.42,1712.92,9387],[1795359600000,1712.86,1723.60,1710.01,1718.40,10240],[1795363200000,1718.40,1724.46,1716.37,1722.95,9950],[1795366800000,1722.95,1723.65,1710.18,1714.53,8046],[1795370400000,1714.53,1716.94,1710.02,1714.72,6786],[1795374000000,1714.72,1717.01,1713.50,1715.72,5272],[1795377600000,1715.72,1721.39,1711.87,1720.96,4052],[1795381200000,1720.97,1729.77,1718.83,1720.40,6111],[1795384800000,1720.39,1721.80,1711.51,1719.28,9877],[1795388400000,1719.29,1727.60,1715.00,1724.33,10604],[1795392000000,1724.34,1727.37,1714.63,1721.57,9203],[1795395600000,1721.57,1722.95,1707.54,1710.63,7641],[1795399200000,1710.64,1711.77,1696.50,1706.34,10304],[1795402800000,1706.33,1752.38,1706.03,1732.42,22741],[1795406400000,1732.41,1736.45,1724.04,1727.08,8548],[1795410000000,1727.08,1737.65,1723.57,1732.33,7801],[1795413600000,1732.34,1735.27,1719.90,1724.47,8706],[1795417200000,1724.47,1728.00,1720.63,1722.58,8950],[1795420800000,1722.59,1727.03,1715.24,1725.25,7160],[1795424400000,1725.25,1734.64,1718.88,1723.41,7788],[1795428000000,1723.41,1727.20,1720.00,1724.96,8839],[1795431600000,1724.95,1729.79,1721.65,1725.58,5947],[1795435200000,1725.58,1726.48,1713.33,1721.97,8961],[1795438800000,1721.97,1813.00,1718.70,1810.16,39578],[1795442400000,1810.15,1845.07,1771.96,1779.09,106161],[1795446000000,1779.06,1796.72,1766.05,1773.85,34055],[1795449600000,1773.82,1779.12,1752.41,1769.75,20928],[1795453200000,1769.75,1769.75,1730.17,1743.17,29069],[1795456800000,1743.16,1749.40,1736.89,1740.17,10728],[1795460400000,1740.15,1749.59,1715.37,1731.84,18008],[1795464000000,1731.84,1736.11,1720.29,1725.51,15050],[1795467600000,1725.51,1729.88,1712.62,1724.25,13262],[1795471200000,1724.24,1724.33,1703.52,1712.49,13238],[1795474800000,1712.48,1719.77,1704.50,1710.65,21515],[1795478400000,1710.61,1713.91,1702.26,1711.06,12878],[1795482000000,1711.06,1721.88,1702.35,1705.77,8648],[1795485600000,1705.78,1709.87,1683.71,1685.04,22246],[1795489200000,1685.04,1697.46,1669.00,1696.44,18730],[1795492800000,1696.44,1707.63,1694.80,1699.97,9601],[1795496400000,1699.97,1709.99,1697.77,1706.00,10690],[1795500000000,1706.01,1706.35,1697.58,1700.37,6522],[1795503600000,1700.37,1702.00,1693.15,1697.98,7777],[1795507200000,1697.97,1703.65,1689.61,1692.58,12202],[1795510800000,1692.59,1693.88,1675.71,1683.65,11693],[1795514400000,1683.65,1689.29,1672.70,1684.17,9949],[1795518000000,1684.16,1704.00,1677.78,1702.63,9847],[1795521600000,1702.63,1708.16,1694.53,1704.30,11774],[1795525200000,1704.30,1706.40,1680.62,1689.62,21037],[1795528800000,1689.61,1706.00,1682.72,1693.71,22794],[1795532400000,1693.70,1697.16,1667.56,1677.73,25417],[1795536000000,1677.73,1681.67,1664.18,1668.21,16586],[1795539600000,1668.21,1687.71,1665.61,1685.43,13199],[1795543200000,1685.43,1689.43,1678.84,1678.85,10559],[1795546800000,1678.84,1685.29,1673.58,1673.70,9855],[1795550400000,1673.71,1682.31,1667.01,1676.24,7394],[1795554000000,1676.17,1682.60,1673.00,1680.53,6298],[1795557600000,1680.53,1688.55,1679.76,1685.55,7481],[1795561200000,1685.55,1686.10,1677.75,1680.11,5354],[1795564800000,1680.10,1680.11,1667.60,1673.53,6504],[1795568400000,1673.53,1675.00,1653.43,1658.35,11290],[1795572000000,1658.35,1662.38,1651.30,1656.24,7514],[1795575600000,1656.22,1671.46,1649.10,1664.44,11494],[1795579200000,1664.43,1667.19,1653.67,1660.33,8249],[1795582800000,1660.33,1663.47,1652.96,1657.30,7984],[1795586400000,1657.30,1663.79,1653.28,1660.17,8875],[1795590000000,1660.17,1665.52,1633.11,1640.95,27296],[1795593600000,1640.95,1656.80,1638.01,1653.28,12531],[1795597200000,1653.28,1653.74,1634.81,1645.38,8450],[1795600800000,1645.37,1649.22,1641.73,1648.74,6434],[1795604400000,1648.76,1649.72,1635.33,1638.83,8650],[1795608000000,1638.83,1649.03,1636.59,1647.88,14746],[1795611600000,1647.88,1654.90,1623.84,1632.13,33041],[1795615200000,1632.12,1648.04,1608.86,1646.20,38103],[1795618800000,1646.20,1671.62,1624.39,1648.60,40409],[1795622400000,1648.59,1662.00,1630.00,1645.42,25314],[1795626000000,1645.41,1686.66,1642.13,1679.15,31059],[1795629600000,1679.13,1696.24,1675.83,1680.46,19347],[1795633200000,1680.44,1698.72,1679.45,1684.34,31807],[1795636800000,1684.35,1692.07,1679.04,1689.99,14595],[1795640400000,1690.00,1694.00,1686.08,1686.17,8376],[1795644000000,1686.16,1689.03,1681.76,1686.88,7337],[1795647600000,1686.88,1696.92,1680.63,1692.65,14206],[1795651200000,1692.65,1730.00,1690.48,1697.47,24846],[1795654800000,1697.46,1707.05,1695.15,1702.58,7106],[1795658400000,1702.59,1709.21,1695.41,1698.62,6627],[1795662000000,1698.62,1702.17,1692.95,1697.83,13898],[1795665600000,1697.82,1707.08,1697.60,1702.57,5008],[1795669200000,1702.56,1703.93,1693.59,1694.73,6955],[1795672800000,1694.74,1695.01,1682.51,1687.34,9252],[1795676400000,1687.34,1694.40,1686.10,1689.76,15797],[1795680000000,1689.76,1702.90,1687.40,1701.18,14288],[1795683600000,1701.18,1706.06,1698.31,1703.91,5155],[1795687200000,1703.90,1705.00,1693.18,1695.04,5093],[1795690800000,1695.05,1702.10,1693.25,1700.36,4984],[1795694400000,1700.35,1711.68,1699.47,1706.50,9427],[1795698000000,1706.49,1708.71,1702.20,1704.31,6651],[1795701600000,1704.32,1707.82,1696.97,1697.99,8149],[1795705200000,1697.99,1697.99,1667.94,1692.54,19342],[1795708800000,1692.55,1698.31,1683.37,1692.09,10922],[1795712400000,1692.09,1696.20,1690.23,1694.24,7063],[1795716000000,1694.23,1704.33,1691.81,1700.33,7407],[1795719600000,1700.32,1708.72,1699.29,1704.58,3781],[1795723200000,1704.57,1706.43,1702.57,1704.50,3862],[1795726800000,1704.50,1710.38,1703.88,1705.12,4057],[1795730400000,1705.12,1705.12,1690.80,1693.74,5825],[1795734000000,1693.74,1693.76,1683.88,1689.85,13940],[1795737600000,1689.85,1702.00,1687.43,1701.30,7115],[1795741200000,1701.30,1704.73,1698.19,1702.00,5095],[1795744800000,1702.00,1739.02,1701.10,1722.15,33791],[1795748400000,1722.15,1734.45,1721.97,1728.64,8129],[1795752000000,1728.64,1742.25,1725.75,1732.25,8588],[1795755600000,1732.25,1755.22,1731.70,1741.71,13782],[1795759200000,1741.72,1743.64,1732.53,1734.43,11133],[1795762800000,1734.44,1737.99,1726.38,1735.44,17579],[1795766400000,1735.43,1744.00,1728.44,1731.00,23719],[1795770000000,1731.00,1736.87,1728.07,1728.24,11686],[1795773600000,1728.23,1731.53,1726.13,1729.99,5955],[1795777200000,1729.98,1731.72,1717.54,1724.04,9057],[1795780800000,1724.03,1725.19,1717.97,1725.07,9643],[1795784400000,1725.07,1728.59,1715.25,1724.43,11453],[1795788000000,1724.36,1726.63,1652.08,1654.84,50654],[1795791600000,1654.84,1679.12,1634.03,1672.46,46885],[1795795200000,1672.46,1687.60,1665.77,1669.63,15636],[1795798800000,1669.63,1674.39,1656.77,1672.03,13506],[1795802400000,1672.03,1673.79,1666.65,1671.56,5406],[1795806000000,1671.56,1675.74,1669.61,1671.26,5000],[1795809600000,1671.26,1671.40,1664.12,1667.45,4377],[1795813200000,1667.45,1669.20,1663.34,1663.49,18496],[1795816800000,1663.48,1663.67,1653.96,1656.73,7860],[1795820400000,1656.73,1663.02,1656.72,1662.48,4965],[1795824000000,1662.48,1667.03,1661.68,1661.68,4414],[1795827600000,1661.68,1671.27,1659.76,1669.62,4250],[1795831200000,1669.63,1672.80,1662.79,1664.55,12673],[1795834800000,1664.55,1665.60,1663.11,1663.97,1564]], '1d': [[1780358400000,2006.73,2006.78,1839.02,1859.84,556886],[1780444800000,1859.84,1893.07,1769.62,1813.05,584760],[1780531200000,1813.05,1820.50,1717.28,1770.77,648306],[1780617600000,1770.76,1774.99,1540.19,1583.40,1257013],[1780704000000,1583.40,1601.22,1505.68,1569.69,558458],[1780790400000,1569.68,1721.93,1564.10,1690.51,458281],[1780876800000,1690.50,1714.50,1645.00,1690.49,480027],[1780963200000,1690.48,1696.88,1614.02,1639.52,384147],[1781049600000,1639.52,1667.96,1603.44,1621.59,290791],[1781136000000,1621.60,1693.59,1621.60,1673.46,278508],[1781222400000,1673.46,1691.07,1652.09,1666.41,201888],[1781308800000,1666.42,1697.28,1662.20,1681.18,106752],[1781395200000,1681.19,1732.28,1654.90,1725.62,178010],[1781481600000,1725.63,1849.54,1709.66,1796.13,464135],[1781568000000,1796.14,1839.77,1758.00,1792.99,353578],[1781654400000,1793.00,1810.21,1725.34,1750.60,334498],[1781740800000,1750.61,1762.99,1671.79,1711.11,312481],[1781827200000,1711.11,1719.51,1679.11,1711.19,165078],[1781913600000,1711.18,1749.55,1704.06,1741.08,159792],[1782000000000,1741.08,1741.45,1702.00,1706.94,123762],[1782086400000,1706.94,1779.90,1706.94,1728.19,262657],[1782172800000,1728.19,1736.25,1635.65,1667.13,248262],[1782259200000,1667.13,1693.67,1552.95,1622.17,355728],[1782345600000,1622.18,1660.54,1532.90,1567.84,440671],[1782432000000,1567.86,1594.70,1512.00,1578.68,423691],[1782518400000,1578.68,1611.02,1562.86,1573.99,131592],[1782604800000,1574.00,1588.82,1548.37,1571.96,140181],[1782691200000,1571.96,1637.58,1550.43,1613.07,309969],[1782777600000,1613.07,1614.41,1550.20,1572.01,222057],[1782864000000,1572.00,1646.26,1552.92,1609.58,306536],[1782950400000,1609.59,1725.00,1597.22,1700.57,373454],[1783036800000,1700.57,1775.78,1694.72,1758.21,244417],[1783123200000,1758.22,1807.65,1744.09,1780.64,190880],[1783209600000,1780.64,1808.00,1748.79,1785.65,389673],[1783296000000,1785.65,1833.40,1728.95,1799.56,305879],[1783382400000,1799.56,1813.16,1757.57,1771.45,241537],[1783468800000,1771.45,1785.00,1713.44,1743.54,225231],[1783555200000,1743.55,1762.36,1721.93,1745.16,173705],[1783641600000,1745.17,1812.00,1737.68,1796.85,215606],[1783728000000,1796.85,1830.00,1786.58,1787.76,178703],[1783814400000,1787.76,1826.92,1779.46,1806.80,141073],[1783900800000,1806.80,1846.00,1750.20,1776.72,295032],[1783987200000,1776.71,1896.14,1773.41,1891.87,368914],[1784073600000,1891.87,1946.52,1864.38,1917.86,319801],[1784160000000,1917.86,1929.48,1857.54,1864.71,271689],[1784246400000,1864.71,1871.08,1803.05,1841.93,253028],[1784332800000,1841.94,1867.58,1837.58,1862.61,92598],[1784419200000,1862.61,1879.38,1851.71,1872.23,143923],[1784505600000,1872.24,1918.16,1843.14,1904.77,271196],[1784592000000,1904.77,1953.00,1900.74,1930.09,326966],[1784678400000,1930.09,1956.45,1910.68,1934.25,251141],[1784764800000,1934.26,1941.50,1869.44,1878.38,219789],[1784851200000,1878.38,1909.80,1848.09,1861.44,200795],[1784937600000,1861.44,1877.07,1851.22,1874.89,88434],[1785024000000,1874.88,1967.36,1873.85,1954.72,153234],[1785110400000,1954.72,1981.24,1882.49,1892.53,342451],[1785196800000,1892.53,1929.67,1856.88,1922.23,289225],[1785283200000,1922.22,1935.68,1872.00,1910.72,298562],[1785369600000,1910.72,1936.99,1893.99,1918.31,176532],[1785456000000,1918.32,1936.15,1848.70,1862.60,242905],[1785542400000,1862.60,1875.45,1822.06,1844.94,108887],[1785628800000,1844.95,1898.50,1843.67,1885.36,123655],[1785715200000,1885.36,1885.95,1828.62,1860.50,175607],[1785801600000,1860.50,1882.44,1848.38,1869.75,185255],[1785888000000,1869.74,1928.00,1855.50,1908.90,238330],[1785974400000,1908.91,1920.51,1892.04,1904.10,177530],[1786060800000,1904.10,1943.02,1894.35,1914.18,210277],[1786147200000,1914.19,1926.72,1912.27,1916.74,56872],[1786233600000,1916.75,1938.22,1907.56,1910.65,87855],[1786320000000,1910.65,1931.57,1867.96,1873.16,209809],[1786406400000,1873.16,1897.80,1853.62,1882.59,193301],[1786492800000,1882.58,1925.00,1873.29,1879.81,171256],[1786579200000,1879.80,1900.00,1863.67,1886.15,154141],[1786665600000,1886.16,1891.30,1864.28,1882.20,108124],[1786752000000,1882.20,1886.59,1876.01,1882.64,48197],[1786838400000,1882.64,1892.31,1869.17,1876.00,68574],[1786924800000,1876.01,1918.71,1872.46,1913.60,175727],[1787011200000,1913.59,1923.27,1885.78,1917.85,144437],[1787097600000,1917.85,2333.65,1906.00,2252.80,799553],[1787184000000,2252.81,2360.00,2221.54,2326.82,648621],[1787270400000,2326.83,2546.78,2324.99,2516.30,740663],[1787356800000,2516.31,2529.99,2385.00,2422.60,485165],[1787443200000,2422.60,2484.62,2355.71,2463.41,378847],[1787529600000,2463.42,2532.95,2424.73,2482.31,467435],[1787616000000,2482.31,2532.50,2414.64,2442.64,341389],[1787702400000,2442.65,2515.38,2432.32,2506.78,250583],[1787788800000,2506.78,2566.53,2481.74,2510.94,336914],[1787875200000,2510.94,2535.05,2405.97,2442.80,361082],[1787961600000,2442.79,2459.76,2430.45,2457.67,103524],[1788048000000,2457.67,2534.98,2387.28,2416.88,268298],[1788134400000,2416.89,2489.95,2401.35,2467.65,265222],[1788220800000,2467.64,2485.50,2383.34,2418.57,276588],[1788307200000,2418.58,2429.00,2356.41,2391.92,285610],[1788393600000,2391.91,2529.84,2370.14,2507.51,351147],[1788480000000,2507.50,2546.66,2431.61,2455.85,412268],[1788566400000,2455.86,2493.57,2444.47,2480.34,130097],[1788652800000,2480.33,2526.20,2460.92,2514.48,217690],[1788739200000,2514.48,2536.64,2466.00,2490.16,256448],[1788825600000,2490.16,2507.99,2441.68,2485.06,244422],[1788912000000,2485.07,2523.30,2442.44,2468.13,301746],[1788998400000,2468.14,2484.76,2405.85,2438.27,347434],[1789084800000,2438.27,2665.99,2433.77,2516.43,639602],[1789171200000,2516.44,2546.01,2508.64,2525.93,159918],[1789257600000,2525.92,2527.56,2462.02,2477.10,216471],[1789344000000,2477.10,2615.00,2464.71,2515.75,355412],[1789430400000,2515.72,2520.00,2358.88,2398.26,442621],[1789516800000,2398.26,2430.64,2369.11,2418.26,321896],[1789603200000,2418.26,2483.74,2413.56,2447.28,237880],[1789689600000,2447.28,2646.00,2436.89,2612.14,507313],[1789776000000,2612.14,2668.00,2602.94,2632.69,181455],[1789862400000,2632.70,2649.89,2564.33,2645.21,221401],[1789948800000,2645.21,2807.34,2643.71,2776.19,573090],[1790035200000,2776.20,2777.55,2715.91,2753.63,303016],[1790121600000,2753.63,2789.00,2635.39,2684.71,331711],[1790208000000,2684.70,2706.00,2600.15,2688.05,266808],[1790294400000,2688.06,2743.00,2667.33,2691.61,234698],[1790380800000,2691.62,2697.79,2664.79,2696.33,86484],[1790467200000,2696.33,2724.12,2669.78,2688.65,153366],[1790553600000,2688.65,2721.42,2635.69,2688.71,291824],[1790640000000,2688.71,2748.60,2652.20,2677.98,315936],[1790726400000,2677.98,2738.51,2656.92,2686.01,271935],[1790812800000,2686.01,2722.00,2673.13,2706.42,263392],[1790899200000,2706.43,2777.33,2650.88,2668.59,423664],[1790985600000,2668.59,2690.00,2665.67,2687.23,79161],[1791072000000,2687.24,2739.50,2686.54,2726.94,97904],[1791158400000,2726.93,2738.00,2679.63,2709.98,270468],[1791244800000,2709.99,2725.13,2683.73,2697.49,231675],[1791331200000,2697.49,2699.80,2538.06,2574.14,436408],[1791417600000,2574.15,2587.28,2406.11,2474.80,421749],[1791504000000,2474.88,2520.54,2471.05,2487.70,171815],[1791590400000,2487.69,2519.51,2486.03,2506.52,123654],[1791676800000,2506.52,2555.22,2497.85,2536.94,200031],[1791763200000,2536.94,2579.88,2443.00,2447.17,279108],[1791849600000,2447.16,2538.52,2409.09,2497.95,261690],[1791936000000,2497.94,2530.44,2403.69,2421.60,324254],[1792022400000,2421.61,2467.05,2318.00,2442.08,446113],[1792108800000,2442.07,2494.00,2393.48,2423.54,279990],[1792195200000,2423.55,2441.66,2356.79,2402.82,128823],[1792281600000,2402.81,2430.00,2329.00,2410.31,173436],[1792368000000,2410.31,2446.27,2385.18,2408.01,170017],[1792454400000,2408.00,2478.00,2372.62,2449.20,242510],[1792540800000,2449.19,2526.62,2436.87,2473.76,340373],[1792627200000,2473.77,2482.49,2360.32,2389.14,319089],[1792713600000,2389.13,2417.77,2351.55,2387.60,215369],[1792800000000,2387.61,2390.24,2282.46,2358.82,199840],[1792886400000,2358.82,2371.52,2308.70,2329.87,116810],[1792972800000,2329.86,2344.72,2293.09,2324.55,192212],[1793059200000,2324.55,2364.35,2297.44,2350.36,206347],[1793145600000,2350.35,2391.55,2323.20,2359.68,178365],[1793232000000,2359.69,2379.55,2233.00,2253.13,412039],[1793318400000,2253.13,2262.49,2174.08,2245.54,463451],[1793404800000,2245.54,2268.76,2237.00,2255.66,59506],[1793491200000,2255.65,2278.00,2247.84,2275.31,90147],[1793577600000,2275.30,2317.84,2237.38,2253.29,252360],[1793664000000,2253.30,2309.00,2241.15,2274.77,147358],[1793750400000,2274.77,2450.00,2226.44,2424.61,342176],[1793836800000,2424.60,2437.10,2206.28,2238.01,364080],[1793923200000,2238.01,2254.26,2210.00,2238.67,210402],[1794009600000,2238.66,2251.54,2223.15,2240.24,65427],[1794096000000,2240.24,2246.00,2060.00,2127.46,193733],[1794182400000,2127.46,2160.50,2083.10,2135.24,302143],[1794268800000,2135.23,2136.77,2006.00,2053.21,335223],[1794355200000,2053.22,2103.78,2035.83,2056.36,194181],[1794441600000,2056.35,2066.42,1983.82,2019.74,237676],[1794528000000,2019.73,2021.11,1895.95,1929.88,373647],[1794614400000,1929.88,1936.49,1729.16,1769.20,470322],[1794700800000,1769.28,1845.18,1711.08,1835.35,449664],[1794787200000,1835.35,1866.89,1787.11,1820.67,302712],[1794873600000,1820.68,1843.49,1751.39,1824.88,363812],[1794960000000,1824.87,1826.58,1732.83,1777.19,293148],[1795046400000,1777.19,1817.57,1736.28,1757.32,302465],[1795132800000,1757.31,1770.55,1581.47,1623.09,666440],[1795219200000,1623.10,1716.58,1538.00,1685.63,620094],[1795305600000,1685.62,1732.52,1648.35,1724.33,234150],[1795392000000,1724.34,1845.07,1696.50,1710.65,444179],[1795478400000,1710.61,1721.88,1664.18,1680.11,298529],[1795564800000,1680.10,1698.72,1608.86,1692.65,403608],[1795651200000,1692.65,1730.00,1667.94,1689.85,219434],[1795737600000,1689.85,1755.22,1634.03,1662.48,349511],[1795824000000,1662.48,1672.80,1659.76,1664.58,23575]] };

var state = {
  side:'buy', op:'swap', tier:'D',
  gwei:0.55, gwMode:'snapshot', gwPreset:0.55, gwTouched:false,
  base:[], sample:null, tip:0, block:0,
  px:0, pxChg:0, high:0, low:0, vol:0,
  rangeLabel:'24j', tickerLive:false, tTime:'—',
  tf:'1h', candles:[], src:'load', hover:null, hoverY:0
};

/* =========================================================
   FORMAT (id-ID)
   ========================================================= */
function $(id){ return document.getElementById(id); }
function nf(v,d){ d=(d===undefined)?2:d;
  if(!isFinite(v)) return '—';
  return Number(v).toLocaleString('id-ID',{minimumFractionDigits:d,maximumFractionDigits:d}); }
function nf0(v){ return isFinite(v)?Math.round(v).toLocaleString('id-ID'):'—'; }
function usd(v,d){ return '$'+nf(v,d); }
function parseNum(s){
  var t=String(s).trim();
  if(t.indexOf(',')>=0 && t.indexOf('.')>=0) t=t.split('.').join('');   /* 1.500,5 → 1500,5 */
  t=t.split(',').join('.');                                            /* 1500,5 → 1500.5 */
  var n=parseFloat(t);
  return isFinite(n)?n:NaN;
}
function fmtGwei(g){
  if(!isFinite(g)) return '—';
  if(g<0.1) return nf(g,3);
  if(g<100) return nf(g,2);
  return nf(g,1);
}
function fmtEth(v){
  if(!isFinite(v)) return '—';
  return v<0.001 ? nf(v,8) : nf(v,6);
}
function fmtBps(v){ if(!isFinite(v)) return '—';
  if(v<0.01) return nf(v,3);
  if(v<1) return nf(v,2);
  return nf(v,1); }
function pad2(n){ return n<10?'0'+n:''+n; }
function clockNow(){ var d=new Date(); return pad2(d.getHours())+':'+pad2(d.getMinutes())+':'+pad2(d.getSeconds()); }

/* =========================================================
   MATH: gas → USD, kuotasi harga akhir
   ========================================================= */
function gasEth(units){ return units * state.gwei * 1e-9; }
function gasUsd(units){ return gasEth(units) * state.px; }

function computeRows(){
  var amt=parseNum($('amt').value);
  if(!isFinite(amt)||amt<0) amt=0;
  var buy = state.side==='buy';
  return TIERS.map(function(t){
    var g = t.gas[state.op];
    var ge = gasEth(g), gu = gasUsd(g);
    var tokens, total, eff, delta;
    if(buy){
      tokens = state.px>0 ? (amt/state.px)*(1-SLIP) : 0;      /* ETH diterima (slippage) */
      total  = amt + gu;                                      /* total bayar = nominal + gas */
      eff    = tokens>0 ? total/tokens : 0;                   /* USDT per ETH */
      delta  = tokens>0 && state.px>0 ? (gu/tokens)/state.px*10000 : 0;
    }else{
      tokens = Math.max(0, amt*state.px*(1-SLIP) - gu);       /* USDT diterima bersih */
      total  = tokens;
      eff    = amt>0 ? tokens/amt : 0;
      delta  = amt>0 && state.px>0 ? (gu/amt)/state.px*10000 : 0;
    }
    return { t:t, g:g, ge:ge, gu:gu, tokens:tokens, total:total, eff:eff, delta:delta, amt:amt, buy:buy };
  });
}

/* =========================================================
   CHART (candle ETH/USDT asli)
   ========================================================= */
function axisLabel(ts){
  var d=new Date(ts), tf=state.tf;
  if(tf==='1d') return d.toLocaleDateString('id-ID',{day:'2-digit',month:'short'});
  if(tf==='1h'||tf==='4h') return d.toLocaleString('id-ID',{day:'2-digit',month:'short',hour:'2-digit',minute:'2-digit'});
  return d.toLocaleString('id-ID',{hour:'2-digit',minute:'2-digit'});
}
function fullTime(ts){
  return new Date(ts).toLocaleString('id-ID',{weekday:'short',day:'2-digit',month:'short',hour:'2-digit',minute:'2-digit'});
}

function drawChart(){
  var cv=$('chart'); if(!cv) return;
  var rect=cv.getBoundingClientRect();
  if(rect.width<20||rect.height<20) return;
  var dpr=window.devicePixelRatio||1;
  cv.width=Math.round(rect.width*dpr); cv.height=Math.round(rect.height*dpr);
  var ctx=cv.getContext('2d'); ctx.setTransform(dpr,0,0,dpr,0,0);
  var W=rect.width, H=rect.height;
  var c=state.candles;
  if(!c||!c.length){ ctx.clearRect(0,0,W,H); return; }

  var padL=6, padR=66, padT=8, padB=20;
  var volH=Math.max(34,Math.round((H-padT-padB)*0.16));
  var pTop=padT, pBot=H-padB-volH-8;

  var hi=-Infinity, lo=Infinity, i, k;
  for(i=0;i<c.length;i++){ k=c[i]; if(k[2]>hi)hi=k[2]; if(k[3]<lo)lo=k[3]; }
  var span=(hi-lo)||1, pad=span*0.07;
  var LO=lo-pad, HI=hi+pad;
  function y(p){ return pTop+(pBot-pTop)*(1-(p-LO)/(HI-LO)); }

  var n=c.length, plotW=W-padR-padL, cw=plotW/n;
  function x(idx){ return padL+cw*idx+cw/2; }
  state._sc={LO:LO,HI:HI,pTop:pTop,pBot:pBot,padL:padL,cw:cw,n:n,W:W,H:H,padR:padR};

  ctx.clearRect(0,0,W,H);

  /* grid + label harga */
  ctx.font='10px "IBM Plex Mono",monospace';
  ctx.textBaseline='middle'; ctx.textAlign='left';
  for(i=0;i<=4;i++){
    var p=LO+(HI-LO)*i/4, yy=Math.round(y(p))+0.5;
    ctx.strokeStyle='#1a1e25';
    ctx.beginPath(); ctx.moveTo(padL,yy); ctx.lineTo(W-padR,yy); ctx.stroke();
    ctx.fillStyle='#626b78'; ctx.fillText(nf(p,2), W-padR+6, yy);
  }

  /* grid + label waktu */
  var ticks=6;
  ctx.textAlign='center'; ctx.textBaseline='top';
  for(i=0;i<ticks;i++){
    var idx=Math.round(i*(n-1)/(ticks-1));
    var xx=x(idx);
    ctx.strokeStyle='#141821';
    ctx.beginPath(); ctx.moveTo(Math.round(xx)+0.5,pTop); ctx.lineTo(Math.round(xx)+0.5,H-padB); ctx.stroke();
    ctx.fillStyle='#626b78';
    var lbl=axisLabel(c[idx][0]);
    var lw=ctx.measureText(lbl).width;
    var lx=Math.min(Math.max(xx,padL+lw/2+2), W-padR-lw/2-2);
    ctx.fillText(lbl, lx, H-padB+5);
  }

  /* volume */
  var vmax=0;
  for(i=0;i<n;i++) if(c[i][5]>vmax) vmax=c[i][5];
  var vTop=pBot+8, vBot=H-padB;
  var bwv=Math.max(1,Math.min(10,cw*0.6));
  for(i=0;i<n;i++){
    k=c[i];
    var upv=k[4]>=k[1];
    var hv=vmax>0?(k[5]/vmax)*(vBot-vTop):0;
    ctx.fillStyle=upv?'rgba(47,169,139,.32)':'rgba(224,90,90,.32)';
    ctx.fillRect(x(i)-bwv/2, vBot-hv, bwv, hv);
  }

  /* candle */
  var bw=Math.max(2,Math.min(14,cw*0.6));
  for(i=0;i<n;i++){
    k=c[i];
    var up=k[4]>=k[1], col=up?'#2fa98b':'#e05a5a';
    var cx=Math.round(x(i))+0.5;
    ctx.strokeStyle=col; ctx.lineWidth=1;
    ctx.beginPath(); ctx.moveTo(cx,y(k[2])); ctx.lineTo(cx,y(k[3])); ctx.stroke();
    var yo=y(k[1]), yc=y(k[4]);
    var top=Math.min(yo,yc), bh=Math.max(1,Math.abs(yc-yo));
    ctx.fillStyle=col;
    ctx.fillRect(Math.round(x(i)-bw/2), Math.round(top), Math.round(bw), Math.round(bh));
  }

  /* harga terakhir */
  var last=c[n-1], lastUp=last[4]>=last[1];
  var ly=Math.round(y(last[4]))+0.5;
  ctx.setLineDash([3,3]);
  ctx.strokeStyle=lastUp?'#2fa98b':'#e05a5a';
  ctx.beginPath(); ctx.moveTo(padL,ly); ctx.lineTo(W-padR,ly); ctx.stroke();
  ctx.setLineDash([]);
  ctx.fillStyle=lastUp?'#2fa98b':'#e05a5a';
  ctx.fillRect(W-padR+1, ly-8, padR-2, 16);
  ctx.fillStyle='#0b0d10'; ctx.font='600 10px "IBM Plex Mono",monospace';
  ctx.textAlign='center'; ctx.textBaseline='middle';
  ctx.fillText(nf(last[4],2), W-padR/2, ly);

  /* crosshair */
  if(state.hover!==null && state.hover<n){
    var hk=c[state.hover];
    var hx=Math.round(x(state.hover))+0.5;
    ctx.setLineDash([2,3]); ctx.strokeStyle='#4a5260'; ctx.lineWidth=1;
    ctx.beginPath(); ctx.moveTo(hx,pTop); ctx.lineTo(hx,H-padB); ctx.stroke();
    var hy=Math.max(pTop,Math.min(pBot,state.hoverY));
    ctx.beginPath(); ctx.moveTo(padL,hy); ctx.lineTo(W-padR,hy); ctx.stroke();
    ctx.setLineDash([]);
    var hp=LO+(HI-LO)*(1-(hy-pTop)/(pBot-pTop));
    ctx.fillStyle='#262c35'; ctx.fillRect(W-padR+1, hy-8, padR-2, 16);
    ctx.fillStyle='#d9dde4'; ctx.font='500 10px "IBM Plex Mono",monospace';
    ctx.textAlign='center'; ctx.textBaseline='middle';
    ctx.fillText(nf(hp,2), W-padR/2, hy);
    var label=axisLabel(hk[0]);
    ctx.font='500 10px "IBM Plex Mono",monospace';
    var tw=ctx.measureText(label).width+12;
    var tx=Math.min(Math.max(hx-tw/2,padL), W-padR-tw);
    ctx.fillStyle='#262c35'; ctx.fillRect(tx, H-padB+1, tw, 15);
    ctx.fillStyle='#d9dde4';
    ctx.fillText(label, tx+tw/2, H-padB+8.5);
  }
}

function showTip(i, evt){
  var c=state.candles, k=c[i];
  var chg=(k[4]/k[1]-1)*100;
  var tip=$('tip');
  tip.innerHTML =
    '<div class="tth">'+fullTime(k[0])+'</div>'+
    '<div class="ttr"><span>Buka</span><b>'+nf(k[1],2)+'</b></div>'+
    '<div class="ttr"><span>Tertinggi</span><b>'+nf(k[2],2)+'</b></div>'+
    '<div class="ttr"><span>Terendah</span><b>'+nf(k[3],2)+'</b></div>'+
    '<div class="ttr"><span>Tutup</span><b>'+nf(k[4],2)+'</b></div>'+
    '<div class="ttr"><span>Perubahan</span><b class="'+(chg>=0?'pos':'neg')+'">'+(chg>=0?'+':'')+nf(chg,2)+'%</b></div>'+
    '<div class="ttr"><span>Volume</span><b>'+nf0(k[5])+' ETH</b></div>';
  tip.style.display='block';
  var wrap=tip.parentNode.getBoundingClientRect();
  var left=evt.clientX-wrap.left+16, top=evt.clientY-wrap.top-12;
  var maxL=wrap.width-tip.offsetWidth-6, maxT=wrap.height-tip.offsetHeight-6;
  if(left>maxL) left=evt.clientX-wrap.left-tip.offsetWidth-16;
  if(left<4) left=4;
  if(top<4) top=4;
  if(top>maxT) top=maxT;
  tip.style.left=left+'px'; tip.style.top=top+'px';
}
function hideTip(){ var t=$('tip'); if(t) t.style.display='none'; }

/* =========================================================
   SPARKLINE GWEI
   ========================================================= */
function offlineSample(){
  if(state.sample) return state.sample;
  var a=[], v=0.55, s=7;
  for(var i=0;i<70;i++){
    s=(s*1103515245+12345)&0x7fffffff;
    var r=s/0x7fffffff;
    v=Math.max(0.12, Math.min(9, v*(0.93+r*0.15)));
    a.push(Math.round(v*1000)/1000);
  }
  state.sample=a;
  return a;
}
function drawSpark(){
  var cv=$('gwSpark'); if(!cv) return;
  var rect=cv.getBoundingClientRect();
  if(rect.width<20||rect.height<10) return;
  var dpr=window.devicePixelRatio||1;
  cv.width=Math.round(rect.width*dpr); cv.height=Math.round(rect.height*dpr);
  var ctx=cv.getContext('2d'); ctx.setTransform(dpr,0,0,dpr,0,0);
  var W=rect.width, H=rect.height;

  var live = state.base.length>=2;
  var data = live ? state.base : offlineSample();
  var min=Math.min.apply(null,data), max=Math.max.apply(null,data);
  var span=(max-min)||1, LO=min-span*0.15, HI=max+span*0.15;
  function y(p){ return 4+(H-14)*(1-(p-LO)/(HI-LO)); }
  function x(i){ return 2+(W-46)*(i/(data.length-1)); }

  ctx.clearRect(0,0,W,H);

  /* label min/max */
  ctx.font='9px "IBM Plex Mono",monospace'; ctx.fillStyle='#626b78';
  ctx.textAlign='left'; ctx.textBaseline='top';
  ctx.fillText(nf(max,3), x(data.length-1)+6, 2);
  ctx.textBaseline='bottom';
  ctx.fillText(nf(min,3), x(data.length-1)+6, H-2);

  /* area + garis */
  var col=live?'#2fa98b':'#626b78';
  var grad=ctx.createLinearGradient(0,0,0,H);
  grad.addColorStop(0, live?'rgba(47,169,139,.28)':'rgba(98,107,120,.22)');
  grad.addColorStop(1,'rgba(47,169,139,0)');
  ctx.beginPath();
  ctx.moveTo(x(0), y(data[0]));
  for(var i=1;i<data.length;i++) ctx.lineTo(x(i), y(data[i]));
  ctx.strokeStyle=col; ctx.lineWidth=1.5; ctx.lineJoin='round'; ctx.stroke();
  ctx.lineTo(x(data.length-1), H-2); ctx.lineTo(x(0), H-2); ctx.closePath();
  ctx.fillStyle=grad; ctx.fill();

  /* titik terakhir */
  var lx=x(data.length-1), ly=y(data[data.length-1]);
  ctx.beginPath(); ctx.arc(lx,ly,2.6,0,Math.PI*2);
  ctx.fillStyle=col; ctx.fill();
  ctx.strokeStyle='#0b0d10'; ctx.lineWidth=1; ctx.stroke();
}

/* =========================================================
   RENDER: topbar + panel gwei
   ========================================================= */
function renderTop(){
  var modeTxt = state.gwMode==='live'?'live rpc' :
                state.gwMode==='manual'?'manual' :
                state.gwMode==='offline'?'offline · snapshot':'snapshot skripsi';
  var modeCls = state.gwMode==='live'?'live' :
                state.gwMode==='manual'?'manual' :
                state.gwMode==='offline'?'offline':'snapshot';

  $('tkMode').className='mode '+modeCls;
  $('tkMode').textContent=modeTxt;
  $('tkGwei').innerHTML=fmtGwei(state.gwei)+' <small>Gwei</small>';
  $('tkBlk').textContent= state.block? '#'+nf0(state.block) : '—';

  var chgCls = state.pxChg>=0?'up':'dn';
  $('tkEth').innerHTML= usd(state.px,2)+' <small class="'+chgCls+'">'+(state.pxChg>=0?'+':'')+nf(state.pxChg,2)+'%</small>';

  /* panel gwei */
  var b=$('gwBadge');
  b.className='badge '+modeCls;
  b.textContent = state.gwMode==='live'?'live · rpc publik' :
                  state.gwMode==='manual'?'manual · preset/slider' :
                  state.gwMode==='offline'?'offline · sampel' : 'snapshot · etherscan 4/6/2026';
  $('gwBig').textContent=fmtGwei(state.gwei);
  var sub;
  if(state.gwMode==='live'&&state.base.length)
    sub='base '+fmtGwei(state.base[state.base.length-1])+' · tip '+fmtGwei(state.tip)+' · blok '+nf0(state.block);
  else if(state.block) sub='mode '+state.gwMode+' · blok '+nf0(state.block);
  else sub='mode '+state.gwMode+' · blok —';
  $('gwSub').textContent=sub;
  $('oGw').textContent=fmtGwei(state.gwei)+' Gwei';
  var r=$('rGw');
  var pos=gweiToPos(state.gwei);
  if(document.activeElement!==r) r.value=pos;

  var chips=$('gwPresets').querySelectorAll('.chip[data-g]');
  for(var i=0;i<chips.length;i++){
    var g=parseFloat(chips[i].getAttribute('data-g'));
    chips[i].classList.toggle('on', state.gwMode!=='live' && state.gwPreset!==null && Math.abs(g-state.gwPreset)<1e-9);
  }
  $('gwLiveBtn').classList.toggle('on', state.gwMode==='live');

  var live=state.base.length>=2;
  $('gwCap').textContent = live
    ? 'base fee · 100 blok terakhir (±12,5% per blok) · ' + nf(Math.min.apply(null,state.base),3) + '–' + nf(Math.max.apply(null,state.base),3) + ' Gwei'
    : 'sampel ilustratif (offline) — klik "ambil nilai live" untuk data blok nyata';

  drawSpark();
}

function gweiToPos(g){ return Math.log10(Math.max(0.01,g)/0.01)/Math.log10(20000)*100; }
function posToGwei(p){ return 0.01*Math.pow(20000, p/100); }

/* =========================================================
   RENDER: chart meta + head
   ========================================================= */
function renderChartMeta(){
  var b=$('srcBadge');
  if(state.src==='live'){ b.className='badge live'; b.textContent='binance · live'; }
  else if(state.src==='saved'){ b.className='badge saved'; b.textContent='data tersimpan'; }
  else if(state.src==='load'){ b.className='badge load'; b.textContent='memuat'; }
  else { b.className='badge err'; b.textContent='gagal · data sebelumnya'; }
}
function renderHead(){
  $('pxBig').textContent=usd(state.px,2);
  var chg=$('pxChg');
  chg.textContent=(state.pxChg>=0?'+':'')+nf(state.pxChg,2)+'% ('+state.rangeLabel+')';
  chg.className='pxchg '+(state.pxChg>=0?'pos':'neg');
  $('kHigh').textContent='Tertinggi ('+state.rangeLabel+')';
  $('kLow').textContent='Terendah ('+state.rangeLabel+')';
  $('kVol').textContent='Volume ('+state.rangeLabel+')';
  $('stHigh').textContent=usd(state.high,2);
  $('stLow').textContent=usd(state.low,2);
  $('stVol').textContent=nf0(state.vol)+' ETH';
  $('stTime').textContent=state.tTime;
}

/* =========================================================
   RENDER: tiket
   ========================================================= */
var QUICK = { buy:['1000','5000','10000','50000'], sell:['0.1','0.5','1','5'] };

function renderTicket(){
  var buy=state.side==='buy';
  $('sideBuy').className=buy?'on buy':'';
  $('sideSell').className=buy?'':'on sell';
  $('lblAmt').textContent=buy?'Jumlah bayar':'Nilai jual';
  $('lblBal').textContent=buy?'saldo simulasi 25.000 USDT':'saldo simulasi 12,40 ETH';
  $('amtUnit').textContent=buy?'USDT':'ETH';

  /* quick chips */
  var q=$('quick'); q.innerHTML='';
  QUICK[state.side].forEach(function(v){
    var b=document.createElement('button');
    b.textContent=v;
    b.onclick=function(){ $('amt').value=v; renderTicket(); renderSummary(); };
    q.appendChild(b);
  });

  /* tier cards */
  var box=$('tiers'); box.innerHTML='';
  TIERS.forEach(function(t){
    var g=t.gas[state.op];
    var el=document.createElement('button');
    el.className='tier'+(state.tier===t.id?' on':'');
    el.style.setProperty('--c',t.hex);
    var dots='';
    for(var i=0;i<SEC_MAX;i++) dots+='<i class="'+(i<t.sec?'on':'')+'"></i>';
    el.innerHTML=
      '<div class="tn"><span>'+t.id+'</span><span class="dots">'+dots+'</span></div>'+
      '<div class="td">'+t.desc+'</div>'+
      '<div class="tg">'+nf0(g)+' <small>gas</small></div>'+
      '<div class="tu">≈ '+usd(gasUsd(g),4)+' @ '+fmtGwei(state.gwei)+' Gwei</div>'+
      '<div class="dp">deploy '+nf0(t.deploy)+' gas</div>';
    el.onclick=function(){ state.tier=t.id; renderTicket(); renderSummary(); };
    box.appendChild(el);
  });

  /* preview kv */
  var rows=computeRows();
  var r=null, i;
  for(i=0;i<rows.length;i++) if(rows[i].t.id===state.tier) r=rows[i];
  var amt=parseNum($('amt').value);
  var ok=isFinite(amt)&&amt>0;

  if(buy){
    $('k1l').textContent='Perkiraan diterima';
    $('k1v').textContent=nf(r.tokens,4)+' ETH';
    $('k4l').textContent='Total bayar (+gas)';
    $('k4v').textContent=nf(r.total,2)+' USDT';
    $('k5l').textContent='Harga akhir (tier '+state.tier+')';
    $('k5v').textContent=nf(r.eff,2)+' USDT/ETH';
  }else{
    $('k1l').textContent='Perkiraan diterima (bersih)';
    $('k1v').textContent=nf(r.tokens,2)+' USDT';
    $('k4l').textContent='Diterima bersih (−gas)';
    $('k4v').textContent=nf(r.total,2)+' USDT';
    $('k5l').textContent='Harga akhir (tier '+state.tier+')';
    $('k5v').textContent=nf(r.eff,2)+' USDT/ETH';
  }
  $('k2v').textContent=usd(state.px,2)+' / ETH';
  $('k3v').textContent=fmtEth(r.ge)+' ETH ('+usd(r.gu,4)+')';
  $('k6v').textContent='+'+fmtBps(r.delta)+' bps';
  $('k6v').className=r.delta>5?'hi':'pos';

  /* hint + disabled */
  var hint=$('hint'), exec=$('exec');
  var bad=false, msg='';
  if(!ok){ bad=true; msg='Masukkan jumlah lebih dari 0.'; }
  else if(buy && !(r.tokens>0)){ bad=true; msg='Jumlah terlalu kecil — perkiraan diterima negatif.'; }
  else if(!buy && r.tokens<=0){ bad=true; msg='Hasil jual tidak menutup biaya gas pada gwei ini.'; }
  hint.style.display=bad?'block':'none';
  hint.textContent=msg;
  exec.disabled=bad;
  exec.textContent='Eksekusi '+OP_LABEL[state.op].toLowerCase()+' · tier '+state.tier;
}

/* =========================================================
   RENDER: ringkasan
   ========================================================= */
function renderSummary(){
  var rows=computeRows();
  var buy=rows[0].buy;
  var tbody=$('cmpBody'); tbody.innerHTML='';

  var minG=Math.min.apply(null,rows.map(function(r){return r.g;}));
  var secure=rows.filter(function(r){return r.t.sec===SEC_MAX;});
  var best=secure[0];
  secure.forEach(function(r){ if(r.g<best.g) best=r; });

  rows.forEach(function(r){
    var tr=document.createElement('tr');
    if(r.t.id===best.t.id) tr.className='rec';
    var pills='';
    if(r.t.id===best.t.id) pills+='<span class="pill recp">★ rekomendasi</span>';
    if(r.g===minG) pills+='<span class="pill cheap">gas termurah</span>';
    var dots='';
    for(var i=0;i<SEC_MAX;i++) dots+='<i class="'+(i<r.t.sec?'on':'')+'"></i>';
    tr.innerHTML=
      '<td><div class="tcell"><span class="tdot" style="background:'+r.t.hex+'"></span>'+
        '<div><div class="nm">'+r.t.id+' · '+r.t.name+pills+'</div>'+
        '<div class="sec">keamanan '+r.t.sec+'/8 <span class="dots" style="--c:'+r.t.hex+';display:inline-flex;vertical-align:-1px;margin-left:4px">'+dots+'</span></div>'+
      '</div></div></td>'+
      '<td class="r mono">'+nf0(r.g)+'<span class="u">'+OP_LABEL[state.op]+'</span></td>'+
      '<td class="r mono">'+fmtEth(r.ge)+'<span class="u">@ '+fmtGwei(state.gwei)+' Gwei</span></td>'+
      '<td class="r mono">'+usd(r.gu,4)+'</td>'+
      '<td class="r mono" style="font-weight:600">'+nf(r.total,2)+'</td>'+
      '<td class="r mono" style="font-weight:600">'+nf(r.eff,2)+'<span class="u">USDT/ETH</span></td>'+
      '<td class="r"><span class="delta '+(r.delta>5?'hi':'lo')+'">+'+fmtBps(r.delta)+' bps</span></td>';
    tbody.appendChild(tr);
  });

  $('thTotal').textContent = buy?'Total bayar (USDT)':'Diterima bersih (USDT)';

  /* meta */
  var amt=rows[0].amt;
  var meta = (buy?'BELI ':'JUAL ')+(buy?nf(amt,2)+' USDT':nf(amt,4)+' ETH')+
             ' · '+OP_LABEL[state.op]+' · slippage 0,30% · '+fmtGwei(state.gwei)+' Gwei'+
             (state.gwMode==='live'?' (live)':state.gwMode==='snapshot'?' (snapshot)':' (manual)')+
             ' · ETH '+usd(state.px,2)+
             (buy?' · diterima '+nf(rows[0].tokens,4)+' ETH':' · diterima '+nf(rows[0].tokens,2)+' USDT');
  $('sumMeta').textContent=meta;

  /* strip deploy */
  var ds=$('deployStrip');
  ds.innerHTML='<span class="lbl">Deploy sekali (gas)</span>';
  TIERS.forEach(function(t){
    var el=document.createElement('span');
    el.className='dchip'; el.style.setProperty('--c',t.hex);
    el.innerHTML='<i>'+t.id+'</i> <b>'+nf0(t.deploy)+'</b> gas · '+usd(gasUsd(t.deploy),4);
    ds.appendChild(el);
  });

  /* bars */
  var bars=$('bars'); bars.innerHTML='';
  var maxB=Math.max.apply(null,rows.map(function(r){return r.gu;}))||1;
  rows.forEach(function(r){
    var d=document.createElement('div'); d.className='bcard';
    d.innerHTML='<div class="k"><span>Tier '+r.t.id+'</span><span>'+r.t.sec+'/8 aman</span></div>'+
      '<div class="v" style="color:'+r.t.hex+'">'+usd(r.gu,4)+'</div>'+
      '<div class="btrack"><div class="bfill" style="width:'+(r.gu/maxB*100).toFixed(1)+'%;background:'+r.t.hex+'"></div></div>';
    bars.appendChild(d);
  });

  /* vonis */
  var c=null, d=null;
  rows.forEach(function(r){ if(r.t.id==='C')c=r; if(r.t.id==='D')d=r; });
  var pct=d.g/c.g*100;
  var selisih=c.gu-d.gu;
  var selisih30=(c.g-d.g)*30e-9*state.px;
  $('verdict').innerHTML=
    '<b>★ Tier D memberi harga akhir terbaik di antara tier berkeamanan penuh.</b> '+
    'Keamanan sama-sama 8/8 dengan Tier C, tetapi gas '+OP_LABEL[state.op].toLowerCase()+' D ('+nf0(d.g)+') hanya '+
    '<b>'+nf(pct,1)+'%</b> dari Tier C ('+nf0(c.g)+') — selisih '+usd(selisih,4)+' per transaksi kini '+
    '('+fmtGwei(state.gwei)+' Gwei) dan '+usd(selisih30,4)+' pada 30 Gwei (ramai). '+
    'Tier A/B memang lebih murah, namun hanya menutup 0/4 dan 1/4 kelas serangan (replay 32 sel, BAB 4). '+
    '<span class="sub">Jumlah gas = biaya gas per token diterima terhadap harga pasar, dalam basis point. Slippage 0,30% berlaku '+
    'sama untuk semua tier, sehingga perbandingan antar tier murni perbedaan gas.</span>';
}

function renderAll(){ renderTop(); renderHead(); renderTicket(); renderSummary(); renderChartMeta(); }

/* =========================================================
   INTERAKSI
   ========================================================= */
$('sideBuy').onclick=function(){ state.side='buy'; $('amt').value='5000'; renderTicket(); renderSummary(); };
$('sideSell').onclick=function(){ state.side='sell'; $('amt').value='1'; renderTicket(); renderSummary(); };

$('ops').onclick=function(e){
  var btn=e.target.closest('button[data-op]'); if(!btn) return;
  state.op=btn.getAttribute('data-op');
  var all=$('ops').querySelectorAll('button');
  for(var i=0;i<all.length;i++) all[i].classList.toggle('on', all[i]===btn);
  renderTicket(); renderSummary();
};

$('amt').addEventListener('input',function(){ renderTicket(); renderSummary(); });

$('rGw').addEventListener('input',function(){
  state.gwei=posToGwei(parseFloat(this.value));
  state.gwMode='manual'; state.gwPreset=null; state.gwTouched=true;
  renderAll();
});
$('gwPresets').onclick=function(e){
  var c=e.target.closest('.chip[data-g]'); if(!c) return;
  state.gwTouched=true;
  state.gwPreset=parseFloat(c.getAttribute('data-g'));
  state.gwMode=Math.abs(state.gwPreset-0.55)<1e-9?'snapshot':'manual';   /* hanya 0,55 = snapshot skripsi */
  state.gwei=state.gwPreset;
  renderAll();
};
$('gwLiveBtn').onclick=function(){ loadGwei('force'); };

$('tfBtns').onclick=function(e){
  var b=e.target.closest('button[data-tf]'); if(!b) return;
  loadTF(b.getAttribute('data-tf'));
};

/* chart hover */
(function(){
  var cv=$('chart');
  cv.addEventListener('mousemove',function(e){
    var sc=state._sc; if(!sc||!state.candles.length) return;
    var r=cv.getBoundingClientRect();
    var mx=e.clientX-r.left, my=e.clientY-r.top;
    var i=Math.floor((mx-sc.padL)/sc.cw);
    i=Math.max(0,Math.min(sc.n-1,i));
    state.hover=i; state.hoverY=my;
    drawChart(); showTip(i,e);
  });
  cv.addEventListener('mouseleave',function(){ state.hover=null; hideTip(); drawChart(); });
})();

/* eksekusi → log */
var busy=false;
$('exec').onclick=function(){
  if(busy||this.disabled) return;
  var rows=computeRows(), r=null;
  rows.forEach(function(x){ if(x.t.id===state.tier) r=x; });
  var amt=r.amt;
  busy=true;
  var btn=$('exec'), orig=btn.textContent;
  btn.classList.add('busy'); btn.textContent='Menyusun transaksi…';
  setTimeout(function(){
    var list=$('histList');
    var empty=list.querySelector('.hempty'); if(empty) empty.parentNode.removeChild(empty);
    var row=document.createElement('div');
    row.className='hrow'; row.style.setProperty('--c',r.t.hex);
    row.innerHTML=
      '<div class="r1"><b>'+(r.buy?'BUY':'SELL')+' '+nf(amt,r.buy?2:4)+' '+(r.buy?'USDT':'ETH')+
      ' → '+nf(r.tokens,r.buy?4:2)+' '+(r.buy?'ETH':'USDT')+'</b><span class="ts">'+clockNow()+'</span></div>'+
      '<div class="r2">'+OP_LABEL[state.op]+' · tier '+r.t.id+' · gas '+fmtEth(r.ge)+' ETH ('+usd(r.gu,4)+
      ') · total '+nf(r.total,2)+' · harga akhir '+nf(r.eff,2)+'</div>';
    list.insertBefore(row, list.firstChild);
    while(list.children.length>6) list.removeChild(list.lastChild);
    btn.classList.remove('busy'); btn.textContent=orig; busy=false;
    $('summary').scrollIntoView({behavior:'smooth',block:'nearest'});
  },420);
};

/* =========================================================
   DATA LIVE
   ========================================================= */
function rpc(method,params){
  return fetch('https://ethereum-rpc.publicnode.com',{
    method:'POST',
    headers:{'Content-Type':'application/json'},
    body:JSON.stringify({jsonrpc:'2.0',id:Date.now(),method:method,params:params||[]})
  }).then(function(r){
    if(!r.ok) throw new Error('rpc http');
    return r.json();
  }).then(function(j){
    if(j.error) throw new Error(j.error.message);
    return j.result;
  });
}

function loadGwei(kind){
  if(kind==='poll' && state.gwMode!=='live') return Promise.resolve();
  return Promise.all([
    rpc('eth_gasPrice'),
    rpc('eth_feeHistory',['0x64','latest',[25,50,75]]),
    rpc('eth_blockNumber')
  ]).then(function(res){
    var gp=parseInt(res[0],16)/1e9;
    var fh=res[1];
    var bases=fh.baseFeePerGas.map(function(h){ return parseInt(h,16)/1e9; });
    var lastBase=bases[bases.length-1];
    var reward=fh.reward&&fh.reward.length?fh.reward[fh.reward.length-1]:null;
    var tip=reward?parseInt(reward[1],16)/1e9:Math.max(0,gp-lastBase);   /* reward[1] = persentil 50 */
    state.base=bases;
    state.tip=tip;
    state.block=parseInt(res[2],16);
    /* jangan timpa pilihan gwei yang sudah disentuh user saat pemuatan awal */
    var apply = kind==='force' || state.gwMode==='live' || (kind==='init' && !state.gwTouched);
    if(apply){ state.gwei=gp; state.gwMode='live'; state.gwPreset=null; }
    renderAll();
  }).catch(function(){
    if(kind==='init' && !state.gwTouched){
      state.gwMode='offline'; state.gwPreset=0.55; state.gwei=0.55;
      renderAll();
    }
  });
}

function deriveFromCandles(){
  var c=state.candles; if(!c.length) return;
  var first=c[0], last=c[c.length-1];
  state.px=last[4];
  state.pxChg=(last[4]/first[1]-1)*100;
  state.high=Math.max.apply(null,c.map(function(k){return k[2];}));
  state.low=Math.min.apply(null,c.map(function(k){return k[3];}));
  state.vol=c.reduce(function(s,k){return s+k[5];},0);
  state.rangeLabel = state.tf==='1h'?'7 hari':state.tf==='1d'?nf0(c.length)+' hari':'periode '+state.tf;
  state.tickerLive=false;
}

function loadTicker(){
  return fetch('https://data-api.binance.vision/api/v3/ticker/24hr?symbol=ETHUSDT')
    .then(function(r){ if(!r.ok) throw new Error('http'); return r.json(); })
    .then(function(j){
      state.px=parseFloat(j.lastPrice);
      state.pxChg=parseFloat(j.priceChangePercent);
      state.high=parseFloat(j.highPrice);
      state.low=parseFloat(j.lowPrice);
      state.vol=parseFloat(j.volume);
      state.rangeLabel='24j';
      state.tickerLive=true;
      state.tTime=clockNow()+' · binance';
    })
    .catch(function(){
      if(!state.tickerLive){ deriveFromCandles(); state.tTime=clockNow()+' · data tersimpan'; }
    })
    .then(function(){ renderTop(); renderHead(); renderTicket(); renderSummary(); });
}

function loadTF(tf){
  var prev=state.tf;
  state.tf=tf; state.hover=null; hideTip();
  var all=$('tfBtns').querySelectorAll('button[data-tf]');
  for(var i=0;i<all.length;i++) all[i].classList.toggle('on', all[i].getAttribute('data-tf')===tf);

  if(EMB[tf]){ state.candles=EMB[tf]; state.src='saved'; }
  renderChartMeta(); drawChart();

  return fetch('https://data-api.binance.vision/api/v3/klines?symbol=ETHUSDT&interval='+tf+'&limit='+TF_LIMIT[tf])
    .then(function(r){ if(!r.ok) throw new Error('http'); return r.json(); })
    .then(function(j){
      if(!Array.isArray(j)||!j.length) throw new Error('empty');
      state.candles=j.map(function(k){
        return [ +k[0], parseFloat(k[1]), parseFloat(k[2]), parseFloat(k[3]), parseFloat(k[4]), parseFloat(k[5]) ];
      });
      state.src='live';
    })
    .catch(function(){
      if(EMB[tf]){ state.candles=EMB[tf]; state.src='saved'; }
      else{
        state.tf=prev;
        state.src='err';
        var all2=$('tfBtns').querySelectorAll('button[data-tf]');
        for(var i=0;i<all2.length;i++) all2[i].classList.toggle('on', all2[i].getAttribute('data-tf')===prev);
      }
    })
    .then(function(){ renderChartMeta(); drawChart(); });
}

/* =========================================================
   INIT
   ========================================================= */
state.candles = EMB['1h'] || [];
state.src = EMB['1h'] ? 'saved' : 'load';
if(state.candles.length){
  var f=state.candles[0], l=state.candles[state.candles.length-1];
  state.px=l[4];
  state.pxChg=(l[4]/f[1]-1)*100;
  state.high=Math.max.apply(null,state.candles.map(function(k){return k[2];}));
  state.low=Math.min.apply(null,state.candles.map(function(k){return k[3];}));
  state.vol=state.candles.reduce(function(s,k){return s+k[5];},0);
  state.rangeLabel='7 hari';
  state.tTime=clockNow()+' · data tersimpan';
}

renderAll();

loadTicker();
loadTF('1h');
loadGwei('init');

setInterval(function(){ if(state.gwMode==='live') loadGwei('poll'); }, 15000);
setInterval(loadTicker, 30000);

if(window.ResizeObserver){
  new ResizeObserver(function(){ drawChart(); }).observe($('chart'));
  new ResizeObserver(function(){ drawSpark(); }).observe($('gwSpark'));
}else{
  window.addEventListener('resize',function(){ drawChart(); drawSpark(); });
}
