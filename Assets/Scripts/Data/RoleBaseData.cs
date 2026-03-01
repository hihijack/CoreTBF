using DefaultNamespace;
using SimpleJSON;
using Sirenix.OdinInspector;
using System.Data;
using System.Text;
using UnityEngine;

namespace Data
{
    /// <summary>
    /// RoleBaseData 表列索引枚举
    /// 新增字段时只需在此处添加，后续索引会自动调整
    /// </summary>
    public enum RoleBaseColumn
    {
        ID = 0,
        Name,
        JobID,
        Model,
        HeadIcon,
        HP,
        Atk,
        Def,
        ResFire,
        ResThunder,
        ResIce,
        ResPoison,
        ResMagic,
        Tenacity,
        Toughness,
        Speed,
        TenClearStiff,
        Skills,
        AiSkillIndexs,
        Dodge
    }

    public class RoleBaseData
    {
        public int ID;
        public string name;
        public int jobID;
        public string model;
        public string headicon;
        public int hp;
        public int[] skills;
        public int atk;
        public int def;
        public int resFire;
        public int resThunder;
        public int resIce;
        public int resPoison;
        public int resMagic;
        public float speed;
        public int tenacity;
        /// <summary>
        /// 坚韧度
        /// </summary>
        public int toughness;
        /// <summary>
        /// 韧性清空硬直时间
        /// </summary>
        public float tenClearStiff;

        public int[] aiSkillIndexs;

        JobBaseData jobData;

        /// <summary>
        /// 闪避
        /// </summary>
        public int dodge;

        public RoleBaseData(IDataReader reader)
        {
            ID = reader.GetInt16((int)RoleBaseColumn.ID);
            name = reader.GetString((int)RoleBaseColumn.Name);
            jobID = reader.GetInt16((int)RoleBaseColumn.JobID);
            model = reader.GetString((int)RoleBaseColumn.Model);
            headicon = reader.GetString((int)RoleBaseColumn.HeadIcon);
            hp = reader.GetInt16((int)RoleBaseColumn.HP);
            atk = reader.GetInt16((int)RoleBaseColumn.Atk);
            def = reader.GetInt16((int)RoleBaseColumn.Def);
            resFire = reader.GetInt16((int)RoleBaseColumn.ResFire);
            resThunder = reader.GetInt16((int)RoleBaseColumn.ResThunder);
            resIce = reader.GetInt16((int)RoleBaseColumn.ResIce);
            resPoison = reader.GetInt16((int)RoleBaseColumn.ResPoison);
            resMagic = reader.GetInt16((int)RoleBaseColumn.ResMagic);
            tenacity = reader.GetInt16((int)RoleBaseColumn.Tenacity);
            toughness = reader.GetInt16((int)RoleBaseColumn.Toughness);
            speed = reader.GetFloat((int)RoleBaseColumn.Speed);
            tenClearStiff = reader.GetFloat((int)RoleBaseColumn.TenClearStiff);

            skills = JSONNode.Parse(reader.GetString((int)RoleBaseColumn.Skills)).AsArray.ToIntArr();

            if (!reader.IsDBNull((int)RoleBaseColumn.AiSkillIndexs))
            {
                JSONNode aiData = JSONNode.Parse(reader.GetString((int)RoleBaseColumn.AiSkillIndexs));
                if (aiData != null)
                {
                    int count = aiData.Count;
                    aiSkillIndexs = new int[count];
                    for (int i = 0; i < count; i++)
                    {
                        aiSkillIndexs[i] = aiData[i].AsInt;
                    }
                }
            }

            dodge = reader.GetInt16((int)RoleBaseColumn.Dodge);
        }

        public JobBaseData JobData 
        { 
            get 
            {
                if (jobData == null)
                {
                    jobData = JobDataer.Inst.Get(jobID);
                }
                return jobData;
            } 
        }

        public string GetPropDesc()
        {
            StringBuilder sb = new StringBuilder();
            sb.AppendLine($"生命:{hp}");
            sb.AppendLine($"攻击力:{atk}");
            sb.AppendLine($"防御力:{def}");
            sb.AppendLine($"火焰抗性:{resFire}");
            sb.AppendLine($"闪电抗性:{resThunder}");
            sb.AppendLine($"黑暗抗性:{resIce}");
            sb.AppendLine($"魔力抗性:{resMagic}");
            sb.AppendLine($"韧性:{tenacity}");
            sb.AppendLine($"强韧度:{toughness}");
            sb.AppendLine($"速度:{speed}");
            return sb.ToString();
        }
    }
}