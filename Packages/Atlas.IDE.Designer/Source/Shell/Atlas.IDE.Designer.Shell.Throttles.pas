/// <summary>Bremsen des Moduls Designer für die Hänger-Sicherung (#4009): anlegen und bei Base anmelden.</summary>
/// <remarks>
/// Normale Takte: Designer-Leiste 200 ms, Atlas-Struktur 300 ms, Ereignis-Karte 1 s. Nach dem ersten Hänger einer Funktion
/// doppelt so lang, nach dem zweiten viermal so lang; die Leiste folgt dem Designer dann später, die Fenster zeigen
/// Änderungen verzögert. Mit dem Scope des Moduls sind die Bremsen wieder abgemeldet.</remarks>
unit Atlas.IDE.Designer.Shell.Throttles;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Designer.Forms.Contract.Throttles;

const
  /// <summary>Normaler Takt der Designer-Leiste in ms.</summary>
  cAtlasDesignerBarMs = 200;
  /// <summary>Normaler Takt der Atlas-Struktur in ms.</summary>
  cAtlasFormStructureMs = 300;
  /// <summary>Normaler Takt der Ereignis-Karte in ms.</summary>
  cAtlasEventMapMs = 1000;

/// <summary>Legt die Bremsen an und meldet sie über AScope an.</summary>
function ProvideDesignerThrottles(const AScope: IAtlasModuleScope): TAtlasDesignerThrottles;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Base.Core.Diagnostics.Throttle;

function ProvideDesignerThrottles(const AScope: IAtlasModuleScope): TAtlasDesignerThrottles;
begin
  Result.Bar := TAtlasTickThrottle.ProvideIn(AScope, TAtlasFeature.DesignerBar, cAtlasDesignerBarMs);
  Result.Structure := TAtlasTickThrottle.ProvideIn(AScope, TAtlasFeature.FormStructure, cAtlasFormStructureMs);
  Result.EventMap := TAtlasTickThrottle.ProvideIn(AScope, TAtlasFeature.EventMap, cAtlasEventMapMs);
end;

end.
