using Data;
using DefaultNamespace;
using System;
using System.Collections.Generic;
using Table.Data;

public enum ECharacterForRaidState
{
    Normal,
    Dying,
    Dead
}

public class CharacterForRaid
{
    public RoleCfg tbRoleData;
    public PropData propData;
    public ECharacterForRaidState state;
    public List<SkillBaseData> lstSkill;

    public CharacterForRaid(int tid)
    { 
        tbRoleData = Tb.RoleCfgTable[tid]; 
       propData = new PropData();
       propData.Init(tbRoleData);

       lstSkill = new List<SkillBaseData>(8);
        for (int i = 0; i < GameCfg.CHARA_SKILL_COUNT; i++)
        {
            if (i < tbRoleData.Skills.Length)
            {
                var skillData = SkillDataer.Inst.Get(tbRoleData.Skills[i]);
                lstSkill.Add(skillData);
            }
            else
            {
                lstSkill.Add(null);
            }
        }

       state = ECharacterForRaidState.Normal;
    }

    internal List<SkillBaseData> GetSkillList()
    {
        return lstSkill;
    }

    internal bool IsSkillEquiped(SkillBaseData skillData)
    {
        if (skillData == null)
        {
            return false;
        }
        else
        {
            return lstSkill.Contains(skillData);
        }
    }

    internal void SetSkill(int skillIndex, SkillBaseData skillData)
    {
        lstSkill[skillIndex] = skillData;
    }
}