using System.Threading;
using DefaultNamespace;
using UnityEngine;
using UnityEngine.UI;

namespace UI
{
    public class UIEnemyPlayerInfo : UIItemBase
    {
        public Image headIcon;
        public Slider sldHP;
        public Slider sldTen;
        public Text txtHP;
        public Slider sldMP;
        public Text txtMP;

        private Character target;
        
        public void SetData(Character target)
        {
            this.target = target;
        }
        
        public override void Refresh()
        {
            if (target == null)
            {
                return;
            }

            GameUtil.SetSprite(headIcon, target.roleData.headicon);

            sldHP.value = (float)target.propData.HP / target.propData.MaxHP;
            sldTen.value = (float)target.propData.Tenacity / target.propData.TenacityMax;
        }

        public void RefreshHP(int targetVal)
        {
            sldHP.value = (float)targetVal / target.propData.MaxHP;
            //txtHP.text = targetVal + "/" + target.propData.MaxHP;
        }

        public void RefreshTen(int targetVal)
        {
            sldTen.value = (float)targetVal / target.propData.TenacityMax;
        }
    }
}