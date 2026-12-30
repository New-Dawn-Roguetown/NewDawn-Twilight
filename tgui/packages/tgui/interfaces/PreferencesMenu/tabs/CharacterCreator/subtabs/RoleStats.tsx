import { useState } from 'react';
import { createPortal } from 'react-dom';
import { useBackendStrict } from 'tgui/backend';
import { Box, Button, Modal, Section } from 'tgui-core/components';
import type { Class, ClassData, RoleBuild, RoleRules } from '../data';

const signed = (value: number) => (value > 0 ? '+' + value : value || '–');

function initialBuild(rules: RoleRules): RoleBuild {
  const values: Record<string, number> = {};
  for (const stat of rules.stats) {
    values[stat.key] = rules.base;
  }
  return { values, major: '', minor: '' };
}

export function RoleStats(props: { cls: Class }) {
  const { cls } = props;
  const { data } = useBackendStrict<ClassData>();
  const [open, setOpen] = useState(false);
  const rules = data.role_stats;
  if (!cls.stat_budget || !rules) {
    return <Box />;
  }
  const otherSlot = !!cls.character_slot && cls.character_slot !== rules.slot;
  return (
    <Box>
      <Button
        icon="scale-balanced"
        color={cls.stat_build ? 'good' : 'transparent'}
        disabled={otherSlot}
        tooltip={
          otherSlot
            ? 'Откройте персонажа в слоте ' + cls.character_slot
            : 'Характеристики · ' + cls.title + ' · ' + cls.stat_budget + ' очк.'
        }
        onClick={() => setOpen(true)}
      />
      {open && !otherSlot && createPortal(
        <StatEditor
          key={rules.slot + ':' + cls.title}
          job={cls.title}
          budget={cls.stat_budget}
          saved={cls.stat_build}
          rules={rules}
          close={() => setOpen(false)}
        />,
        document.body,
      )}
    </Box>
  );
}

type EditorProps = {
  job: string;
  budget: number;
  saved?: RoleBuild | null;
  rules: RoleRules;
  close: () => void;
};

function StatEditor(props: EditorProps) {
  const { job, rules, saved, budget, close } = props;
  const { act } = useBackendStrict();
  const [draft, setDraft] = useState(() => saved || initialBuild(rules));
  const { values, major, minor } = draft;
  const cost = (value: number) =>
    value - rules.base + Math.max(0, value - rules.threshold);
  const remaining = rules.stats.reduce(
    (pool, stat) => pool - cost(values[stat.key]),
    budget,
  );
  const choose = (slot: 'major' | 'minor', stat: string) => {
    const other = slot === 'major' ? 'minor' : 'major';
    setDraft({
      ...draft,
      [slot]: draft[slot] === stat ? '' : stat,
      [other]: draft[other] === stat ? draft[slot] : draft[other],
    });
  };
  const apply = (clear: boolean) => {
    act('set_role_stats', {
      job,
      slot: rules.slot,
      clear: Number(clear),
      build: clear ? null : draft,
    });
    close();
  };

  return (
    <Modal onEscape={close}>
      <Section
        className="PreferencesMenu__Popup"
        width={650}
        title={'Характеристики · ' + job}
        buttons={<Button icon="times" onClick={close} />}
      >
        <div className="RoleStats">
          <div className="RoleStats__summary">
            <div>
              <b>{rules.species}</b> · Персонаж №{rules.slot}
              <div className="RoleStats__hint">
                До {rules.threshold} включительно — 1 очко, выше — 2.
                База от {rules.min} до {rules.max}.
              </div>
            </div>
            <div className="RoleStats__pool">
              <strong>{remaining}</strong> / {budget}
              <div>Осталось очков</div>
            </div>
          </div>
          <div className="RoleStats__row RoleStats__legend">
            <span>Характеристика</span>
            <span>База</span>
            <span>Цена</span>
            <span>Раса</span>
            <span>Возраст</span>
            <span>+2</span>
            <span>+1</span>
            <span>Итог</span>
          </div>
          {rules.stats.map(({ key, label, race, age }) => {
            const value = values[key];
            const price = cost(value + 1) - cost(value);
            const bonus = major === key ? 2 : minor === key ? 1 : 0;
            const adjust = (step: number) =>
              setDraft({ ...draft, values: { ...values, [key]: value + step } });
            return (
              <div className="RoleStats__row" key={key}>
                <b>{label}</b>
                <div className="RoleStats__stepper">
                  <Button
                    icon="minus"
                    tooltip={'Вернуть ' + (cost(value) - cost(value - 1)) + ' очк.'}
                    disabled={value <= rules.min}
                    onClick={() => adjust(-1)}
                  />
                  <b>{value}</b>
                  <Button
                    icon="plus"
                    disabled={value >= rules.max || price > remaining}
                    onClick={() => adjust(1)}
                  />
                </div>
                <span>{value >= rules.max ? 'макс.' : price}</span>
                <span className={race < 0 ? 'color-bad' : race > 0 ? 'color-good' : ''}>
                  {signed(race)}
                </span>
                <span>{signed(age)}</span>
                {(['major', 'minor'] as const).map((slot, index) => (
                  <Button
                    key={slot}
                    selected={draft[slot] === key}
                    onClick={() => choose(slot, key)}
                  >
                    +{2 - index}
                  </Button>
                ))}
                <strong>{value + bonus + race + age}</strong>
              </div>
            );
          })}
          <div className="RoleStats__hint">
            Выберите +2 и +1 для разных характеристик. Расовые и возрастные
            поправки не расходуют очки. Итог показан до черт, эффектов и
            ограничений подкласса.
          </div>
          <div className="RoleStats__hint">
            Для этой роли закупка заменит бросок статпака и числовые
            прибавки роли и подкласса. Остальные роли сохраняют свои настройки.
          </div>
          <div className="RoleStats__actions">
            {saved && (
              <Button.Confirm onClick={() => apply(true)}>
                Вернуть статпак
              </Button.Confirm>
            )}
            <Button onClick={() => setDraft(initialBuild(rules))}>
              Сбросить до {rules.base}
            </Button>
            <div style={{ flex: 1 }} />
            <Button color="transparent" onClick={close}>Отмена</Button>
            <Button
              color="good"
              icon="check"
              disabled={remaining < 0 || !major || !minor || major === minor}
              onClick={() => apply(false)}
            >
              Применить для роли
            </Button>
          </div>
        </div>
      </Section>
    </Modal>
  );
}
