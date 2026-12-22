/// <summary>Bremse des Moduls Analysis für die Hänger-Sicherung (#4009): anlegen und bei Base anmelden.</summary>
/// <remarks>
/// Das Fenster „Unit-Beziehungen“ und das Feld für die Kosten einer interface-Änderung teilen sich einen Takt von 250 ms.
/// Nach dem ersten Hänger ist er doppelt so lang, nach dem zweiten viermal so lang; Fenster und Feld folgen dem Editor dann
/// später. Mit dem Scope des Moduls ist die Bremse wieder abgemeldet.</remarks>
unit Atlas.IDE.Analysis.Shell.Throttles;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Throttle;

const
  /// <summary>Normaler Takt der Unit-Beziehungen in ms.</summary>
  cAtlasUnitRelationsMs = 250;

/// <summary>Legt die Bremse der Unit-Beziehungen an und meldet sie über AScope an.</summary>
function ProvideUnitRelationsThrottle(const AScope: IAtlasModuleScope): IAtlasThrottle;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Base.Core.Diagnostics.Throttle;

function ProvideUnitRelationsThrottle(const AScope: IAtlasModuleScope): IAtlasThrottle;
begin
  Result := TAtlasTickThrottle.ProvideIn(AScope, TAtlasFeature.UnitRelations, cAtlasUnitRelationsMs);
end;

end.
