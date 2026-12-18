using DefaultNamespace;
using SimpleJSON;
using System;
using System.Collections.Generic;
using UnityEngine;

public class FightSkillProcDmgTarget : FightSkillProcessorBase
{
    EDmgPropType _dmgPropType;
    int _ignoreDef;
    bool _enableCrit;
    int _ignoreThoughness;
    public FightSkillProcDmgTarget(ISkillProcOwner owner, JSONNode jsonData, FightSkillConditionBase condition) : base(owner, jsonData, condition)
    {

    }

    public override SkillProcResult Proc(ActionContent content)
    {
        List<Character> targets = GetTargets(content);
        var selfCharacter = owner.GetOwnerCharacter();
        var skill = owner.GetOwnerSkill();
        var skillBaseData = skill.GetBaseData();
        //List<SkillProcResultNode> lstProcResult = new List<SkillProcResultNode>();
        foreach (var target in targets)
        {
            bool isHit = IsHitTarget(content, target);

            if (isHit)
            {
                var oriHP = target.propData.HP;
                var oriTenacity = target.propData.Tenacity;
                var result = selfCharacter.DamageTarget(target, 
                new DmgData() { dmgPrecent = skillBaseData.dmg, resIgnore = _ignoreDef, 
                                isEnableCirt = _enableCrit,
                                dmgPropType = _dmgPropType, timeAtkStiff = skillBaseData.timeAtkStiff, 
                                tenAtk = skillBaseData.dmgTenacity,
                                roughnessIgnore = _ignoreThoughness
                            });

                var curHP = target.propData.HP;
                var curTenacity = target.propData.Tenacity;

                FightState.Inst.eventRecorder.CacheEvent(new FightEventHPHurted(target, oriHP, curHP, result));
                FightState.Inst.eventRecorder.CacheEvent(new FightEventTenHurted(target, oriTenacity, curTenacity - oriTenacity));

                Debug.Log($"Damage Prco:{selfCharacter.roleData.ShowName}->{target.roleData.ShowName}:{result.dmg}");//#########

                if (result.dmg > 0 && target.IsAlive())
                {
                    target.OnHurtd(content);
                }
                target.HandleHPState(content);
            }
            else
            {
                FightState.Inst.eventRecorder.CacheEvent(new FightEventDodge(target));
            }
            //lstProcResult.Add(new SkillProcResultNode() { target = target, isHit = isHit });
        }
        return new SkillProcResult() {  };
    }

    protected override void ParseFrom(JSONNode jsonData)
    {
        _dmgPropType = (EDmgPropType)jsonData[FightDmgKey.PROP_TYPE].AsInt;
        _ignoreDef = jsonData[FightDmgKey.IGNORE_DEF].AsInt;
        _enableCrit = jsonData[FightDmgKey.ENABLE_CRIT].AsBool;
        _ignoreThoughness = jsonData[FightDmgKey.IGNORE_THOUGHNESS].AsInt;
    }
}
