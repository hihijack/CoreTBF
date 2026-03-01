namespace Data
{
    /// <summary>
    /// 战斗参数平衡配置
    /// 定义战斗系统中各种数值计算的平衡常量
    /// </summary>
    public class FightBalanceConfig
    {
        /// <summary>
        /// 速度属性生效上限（百分比）
        /// 用于攻击速度和施法速度的最大生效值
        /// </summary>
        public const float SPEED_MAX = 100f;

        /// <summary>
        /// 速度属性生效下限（百分比）
        /// 速度属性的负值最多生效到此值，避免过度惩罚
        /// </summary>
        public const float SPEED_MIN = -50f;

        /// <summary>
        /// 初始硬直基础系数
        /// 计算公式：初始硬直 = INITIAL_STIFF_COEFFICIENT / 角色速度
        /// </summary>
        public const float INITIAL_STIFF_COEFFICIENT = 5f;

        /// <summary>
        /// 初始硬直最低值（秒）
        /// </summary>
        public const float INITIAL_STIFF_MIN = 0.5f;

        /// <summary>
        /// 反应属性对初始硬直的削减系数
        /// 计算公式：硬直减少量 = 反应值 / REACTION_COEFFICIENT
        /// </summary>
        public const float REACTION_COEFFICIENT = 10f;

        /// <summary>
        /// 速度对后摇时间的影响系数
        /// 计算公式：最终后摇 = 基础后摇 / (1 + 速度 * SPEED_BACKSWING_COEFFICIENT)
        /// </summary>
        public const float SPEED_BACKSWING_COEFFICIENT = 0.01f;
    }
}
