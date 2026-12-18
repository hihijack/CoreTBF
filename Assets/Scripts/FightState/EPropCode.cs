   /// <summary>角色属性代码枚举</summary>
    public enum EPropCode
    {
        /// <summary>当前血量</summary>
        HP,

        /// <summary>最大血量</summary>
        HP_MAX,

        /// <summary>基础攻击</summary>
        ATK_PHY,

        /// <summary>
        /// 基础法术攻击
        /// </summary>
        ATK_MAGIC,
        
        /// <summary>火伤害加成</summary>
        FIRE_ADD,

        /// <summary>电伤害加成</summary>
        THUNDER_ADD,

        /// <summary>冰伤害加成</summary>
        ICE_ADD,

        /// <summary>毒伤害加成</summary>
        POISON_ADD,

        /// <summary>魔法伤害加成</summary>
        MAGIC_ADD,

        /// <summary>护甲：减少受到的物理伤害</summary>
        ARMOR,

        /// <summary>强韧度：减少受到的韧性伤害，减少韧性清空后的硬直</summary>
        TOUGHNESS,

        /// <summary>
        /// 韧性
        /// </summary>
        TENACITY,

       /// <summary>最大韧性</summary>
        TENACITY_MAX,

        /// <summary>无视对方护甲：攻击计算忽略对方护甲（应对高护甲单位）</summary>
        ARMOR_PENETRATE,

        /// <summary>无视对方强韧度：韧性伤害计算忽略对方韧性（应对高韧性单位）</summary>
        TOUGHNESS_PENETRATE,

        /// <summary>无视对方火抗性（应对高抗性单位）</summary>
        FIRE_PENETRATE,

        /// <summary>无视对方电抗性</summary>
        THUNDER_PENETRATE,

        /// <summary>无视对方冰抗性</summary>
        ICE_PENETRATE,

        /// <summary>无视对方毒抗性</summary>
        POISON_PENETRATE,

        /// <summary>无视对方魔法抗性</summary>
        MAGIC_PENETRATE,

        /// <summary>火抗性：100以下百分比减少，100以上恢复</summary>
        FIRE_RESIST,

        /// <summary>电抗性</summary>
        THUNDER_RESIST,

        /// <summary>冰抗性</summary>
        ICE_RESIST,

        /// <summary>毒抗性</summary>
        POISON_RESIST,

        /// <summary>魔法抗性</summary>
        MAGIC_RESIST,

        /// <summary>反应：进入战斗时的默认前摇时间</summary>
        REACTION,

        /// <summary>攻击速度：减少攻击后摇时间</summary>
        ATTACK_SPEED,

        /// <summary>快速施法：减少施法后摇时间</summary>
        CAST_SPEED,

        /// <summary>生命恢复：按时间恢复生命</summary>
        HP_REGEN,

        /// <summary>暴击率：仅物理技能触发</summary>
        CRIT_RATE,

        /// <summary>暴击伤害倍率</summary>
        CRIT_DAMAGE,

        /// <summary>生命汲取：造成物理伤害吸收生命</summary>
        LIFE_STEAL,

        /// <summary>
        /// 受伤加成系数
        /// </summary>
        DMG_HURT_PARAM,
        MP,

        /// <summary>
        /// 闪避
        /// </summary>
        DODGE,
        
        /// <summary>
        /// 灵敏
        /// </summary>
        Sen,
        
        /// <summary>
        /// 信仰
        /// </summary>
        Blief,
        
        /// <summary>
        /// 魔力
        /// </summary>
        Magic,
        
        /// <summary>
        /// 气力
        /// </summary>
        Str,
        
        /// <summary>
        /// 体质
        /// </summary>
        Physique,
        
        /// <summary>
        /// 治疗量基础
        /// </summary>
        Heal,
    }
