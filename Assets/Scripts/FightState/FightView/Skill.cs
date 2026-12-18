using Data;
using DefaultNamespace;
using SimpleJSON;
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Security.Cryptography;
using UnityEngine;

public class Skill : ITriggedable,ISkillProcOwner
{
    SkillBaseData baseData;
    List<FightSkillProcessorBase> lstProcessor;
    Character owner;
    public Skill(Character owner, SkillBaseData baseData)
    {
        this.owner = owner;
        this.baseData = baseData;
        ParseProcessor();
    }

    public SkillBaseData GetBaseData()
    {
        return baseData;
    }

    /// <summary>
    /// 技能效果处理器构建
    /// </summary>
    protected void ParseProcessor()
    {
        if (baseData == null || baseData.data == null)
        {
            return;
        }

        lstProcessor = new List<FightSkillProcessorBase>();
        for (int i = 0; i < baseData.data.Count; i++)
        {
            JSONNode node = baseData.data[i];
            
            //构建条件判断对象
            var conditonNode = node[FightSkillProcKey.CONDITION];
            FightSkillConditionBase condition = FightSkillConditionFactory.Create(conditonNode);

            FightSkillProcessorBase processor = FightSkillProcessorFactory.Crate(this, node, condition);
           
            if (processor != null)
            {
                lstProcessor.Add(processor);
            }
        }
    }

    public void OnDie(ActionContent sourceContent)
    {
        PassiveTried(FightSkillTriType.DIE, sourceContent);
    }

    public void OnHitted(ActionContent sourceContent)
    {
        PassiveTried(FightSkillTriType.HITED, sourceContent);
    }

    public void OnHurtd(ActionContent sourceContent)
    {
        PassiveTried(FightSkillTriType.HURTED, sourceContent);
    }

    public void OnStartAttack(ActionContent sourceContent)
    {
        PassiveTried(FightSkillTriType.START_ATTACK, sourceContent);
    }

    public void OnStartAttacked(ActionContent sourceContent)
    {
        PassiveTried(FightSkillTriType.START_ATTACKED, sourceContent);
    }

    public List<FightSkillProcessorBase> GetPros()
    {
        return lstProcessor;
    }

    /// <summary>
    /// 被动触发
    /// </summary>
    /// <param name="tri"></param>
    /// <param name="content"></param>
    private void PassiveTried(string tri, ActionContent content)
    {
        if (lstProcessor == null)
        {
            return;
        }

        ///触发次数限制
        if (!owner.procTimeMgr.CheckTimeLimit(this))
        {
            return;
        }

        bool tried = false;
        foreach (var proc in lstProcessor)
        {
            if (proc.IsTried(tri) && proc.CheckConditon())
            {
                tried = true;
                break;
            }
        }
        if (tried)
        {
            var newContent = ActionContentFactory.Create(GetOwnerCharacter(), this, content, tri);
            FightState.Inst.skillProcHandler.EnqueueNode(newContent);
        }
    }

    public void PassiveProc(ActionContent content)
    {
        List<Character> targets = null;
        bool tried = false;
        foreach (var proc in lstProcessor)
        {
            if (proc.IsTried(content.tri) && proc.CheckConditon())
            {
                tried = true;
                var targetsT = proc.GetTargets(content);
                proc.CacheTarget(targetsT);
                if (targetsT != null)
                {
                    targets = targetsT;
                }
            }
        }

        if (tried)
        {
            FightState.Inst.eventRecorder.CacheEvent(new FightEventCastSkill(this.owner, this, targets));
        }

        foreach (var proc in lstProcessor)
        {
            if (proc.IsTried(content.tri) && proc.CheckConditon())
            {
                Debug.Log("t>>" + owner.roleData.ShowName + "被动触发:" + content.tri);//##########
                proc.Proc(content);
                proc.CacheTarget(null);
            }
        }

        if (tried)
        {
            owner.OnSkillProc(this);
        }
    }

    /// <summary>
    /// 主动使用
    /// </summary>
    /// <param name="content"></param>
    public void Proc(ActionContent content)
    {
        if (lstProcessor == null)
        {
            return;
        }

        bool success = false;

        List<SkillProcResult> lstResults = new List<SkillProcResult>();

        foreach (var proc in lstProcessor)
        {
            if (proc.IsActive() && proc.CheckConditon())
            {
               var result =  proc.Proc(content);
                lstResults.Add(result);
                success = true;
            }
        }

        if (success)
        {
            //成功发动
            owner.OnSkillProc(this);
        }
    }

    public Character GetOwnerCharacter()
    {
        return owner;
    }

    public Skill GetOwnerSkill()
    {
        return this;
    }

    /// <summary>
    /// 次数限制
    /// </summary>
    /// <returns></returns>
    public bool IsTimeLimitEnable()
    {
        return GetOwnerCharacter().procTimeMgr.CheckTimeLimit(this);
    }

    public void OnBeforeEndTurn(ActionContent sourceContent)
    {
        PassiveTried(FightSkillTriType.BEFORE_END_TRUN, sourceContent);
    }
}
