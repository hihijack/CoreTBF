// file generator by Sheet tool
using System.Collections.Generic;
namespace Table.Data 
{
	public partial class Tb
	{
		static ITableIdxCache _idxCache;

		public static void InitIdxCache(ITableIdxCache idxCache)
		{
			_idxCache = idxCache;
		}
		// from ../C战斗/C战斗阵营枚举表.jztb
		// 代码名
		public class CFightCampCode
		{
			// 友方
			public const int ALLY = 1;
			// 敌方
			public const int ENEMY = 2;
			// 双方
			public const int BOTH = 3;
			// 中立
			public const int NEUTRAL = 4;
			// 混乱
			public const int CHAOS = 5;
		};
		// from ../Main/专精表.jztb
		// 代码名
		public class SpeciaCode
		{
			// 无
			public const int none = 1;
			// 战士
			public const int warrior = 2;
			// 射手
			public const int acrher = 3;
			// 闪电
			public const int thunder = 4;
			// 冰霜
			public const int ice = 5;
			// 火焰
			public const int fire = 6;
			// 毒素
			public const int poison = 7;
			// 暗影
			public const int shadow = 8;
		};
}
}