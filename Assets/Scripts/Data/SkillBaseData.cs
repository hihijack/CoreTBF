using SimpleJSON;
using Sirenix.OdinInspector;
using System;
using System.Data;
using UnityEngine;
using UnityEngine.Timeline;

namespace Data
{
    /// <summary>
    /// 技能数据表列索引枚举
    /// </summary>
    public enum ESkillColumn
    {
        ID,
        Name,
        Type,
        Icon,
        Logic,
        TargetType,
        TimeLimit,
        Dmg,
        DmgTenacity,
        TargetCount,
        TimePower,
        Backswing,
        AnimType,
        TimeAtkStiff,
        Cost,
        TenChangeTo,
        TenChangeToPower,
        Distance,
        Tip,
        TlAsset,
        TlAssetPower,
        Data,
        Ai,
        EnableJob,
        Odds
    }

    public enum ESkillLogic
    {
        Wait,
        Def,
        Atk,
        ExchangeLoc
    }

    public enum EAnimType
    {
        /// <summary>
        /// 体术 - 使用攻击速度加成后摇
        /// </summary>
        Phy,

        /// <summary>
        /// 法术 - 使用施法速度加成后摇
        /// </summary>
        Mag
    }

    public enum ESkillTarget
    {
        None, //不选取目标
        Ally,
        Enemy,
        Self,
        SelfOrAlly
    }
    
    public enum ESkillType
    {
        Active, //主动技能
        Passive, //被动技能
        Temp //触发马甲技能
    }

    public class SkillBaseData
    {
        public int ID;
        public string name;

        public ESkillType type;

        public string icon;

        /// <summary>
        /// 逻辑
        /// </summary>
        public ESkillLogic logic;

        public int timeLimit;

        /// <summary>
        /// 目标类型
        /// </summary>
        public ESkillTarget targetType;

        /// <summary>
        /// 伤害
        /// </summary>
        public float dmg,dmgFire,dmgThunder,dmgIce,dmgPoison,dmgMagic;

        /// <summary>
        /// 目标数量
        /// </summary>
        public int targetCount;

        /// <summary>
        /// 蓄力时间
        /// </summary>
        public float timePower;
        /// <summary>
        /// 后摇
        /// </summary>
        public float backswing;

        public EAnimType animType;

        /// <summary>
        /// 目标硬直
        /// </summary>
        public float timeAtkStiff;
        /// <summary>
        /// 削韧
        /// </summary>
        public int dmgTenacity;
        public int cost;
        public int mpGet;

        /// <summary>
        /// 韧性变化至指定百分比
        /// </summary>
        public float tenChangeTo;

        /// <summary>
        /// 开始蓄力时的韧性变化
        /// </summary>
        public float tenChangeToPower;

        //施法距离
        public int distance;

        public string tip;

        public string tlAsset;
        public string tlAssetPower;

        public JSONNode data;

        public JSONNode ai;

        /// <summary>
        /// 允许的职业ID
        /// </summary>
        public int[] enableJob;

        /// <summary>
        /// 命中率
        /// </summary>
        public int odds;

        public SkillBaseData(IDataReader reader)
        {
            ID = reader.GetInt16((int)ESkillColumn.ID);
            name = reader.GetString((int)ESkillColumn.Name);
            type = (ESkillType)Enum.Parse(typeof(ESkillType), reader.GetString((int)ESkillColumn.Type));
            icon = reader.GetString((int)ESkillColumn.Icon);
            logic = (ESkillLogic)Enum.Parse(typeof(ESkillLogic), reader.GetString((int)ESkillColumn.Logic));
            targetType = (ESkillTarget)Enum.Parse(typeof(ESkillTarget), reader.GetString((int)ESkillColumn.TargetType));
            timeLimit = reader.GetInt16((int)ESkillColumn.TimeLimit);
            dmg = reader.GetInt16((int)ESkillColumn.Dmg) / 100f;
            dmgTenacity = reader.GetInt16((int)ESkillColumn.DmgTenacity);
            targetCount = reader.GetInt16((int)ESkillColumn.TargetCount);
            timePower = reader.GetFloat((int)ESkillColumn.TimePower);
            backswing = reader.GetFloat((int)ESkillColumn.Backswing);
            animType = (EAnimType)Enum.Parse(typeof(EAnimType), reader.GetString((int)ESkillColumn.AnimType));
            timeAtkStiff = reader.GetFloat((int)ESkillColumn.TimeAtkStiff);
            cost = reader.GetInt16((int)ESkillColumn.Cost);
            tenChangeTo = reader.GetFloat((int)ESkillColumn.TenChangeTo);
            tenChangeToPower = reader.GetFloat((int)ESkillColumn.TenChangeToPower);
            distance = reader.GetInt16((int)ESkillColumn.Distance);

            tip = reader.GetString((int)ESkillColumn.Tip);
            tlAsset = reader.IsDBNull((int)ESkillColumn.TlAsset) ? "" : reader.GetString((int)ESkillColumn.TlAsset);
            tlAssetPower = reader.IsDBNull((int)ESkillColumn.TlAssetPower) ? "" : reader.GetString((int)ESkillColumn.TlAssetPower);
            data = reader.IsDBNull((int)ESkillColumn.Data) ? null : JSONNode.Parse(reader.GetString((int)ESkillColumn.Data));

            ai = reader.IsDBNull((int)ESkillColumn.Ai) ? null : JSONNode.Parse(reader.GetString((int)ESkillColumn.Ai));

            JSONNode jsonJob = reader.IsDBNull((int)ESkillColumn.EnableJob) ? null : JSONNode.Parse(reader.GetString((int)ESkillColumn.EnableJob));
            if (jsonJob != null)
            {
                enableJob = jsonJob.AsArray.ToIntArr();
            }

            odds = reader.GetInt16((int)ESkillColumn.Odds);
        }

        public bool IsTargetTypeContainAlly()
        {
            return targetType == ESkillTarget.Ally || targetType == ESkillTarget.SelfOrAlly;
        }

        public bool IsTargetTypeContainSelf()
        {
            return targetType == ESkillTarget.Self || targetType == ESkillTarget.SelfOrAlly;
        }

        public bool IsNeedSelectTarget()
        {
            return targetType != ESkillTarget.None;
        }
    }
}