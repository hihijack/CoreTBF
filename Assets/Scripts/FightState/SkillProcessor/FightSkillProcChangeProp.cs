using DefaultNamespace;
using SimpleJSON;
using System;
using System.Collections.Generic;

/// <summary>
/// 改变属性
/// </summary>
public class FightSkillProcChangeProp : FightSkillActiveableProcBase
{
    EPropCode m_prop;
    int m_valAdd;
    float m_valMul;

    public FightSkillProcChangeProp(ISkillProcOwner owner, JSONNode jsonData, FightSkillConditionBase condition) : base(owner, jsonData, condition)
    {
    }

    public override List<Character> GetTargets(ActionContent content)
    {
        return null;
    }

    public override SkillProcResult Proc(ActionContent content)
    {
        var target = owner.GetOwnerCharacter();
        target.propData.ModifyPropAddVal(m_prop, m_valAdd);
        target.propData.ModifyPropMulVal(m_prop, m_valMul);
        return new SkillProcResult();
    }

    public override SkillProcResult UnProc(ActionContent content)
    {
        var target = owner.GetOwnerCharacter();
        target.propData.ModifyPropAddVal(m_prop, -m_valAdd);
        target.propData.ModifyPropMulVal(m_prop, -m_valMul);
        return new SkillProcResult();
    }

    protected override void ParseFrom(JSONNode jsonData)
    {
        m_prop = (EPropCode)jsonData["prop"].AsInt;
        var tValAdd = jsonData["val_add"];
        var tValMul = jsonData["val_mul"];

        m_valAdd = tValAdd != null ? tValAdd.AsInt : 0;
        m_valMul = tValMul != null ? tValMul.AsFloat : 0f;
    }
}
