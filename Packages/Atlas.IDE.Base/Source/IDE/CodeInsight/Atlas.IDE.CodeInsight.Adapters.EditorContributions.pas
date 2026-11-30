unit Atlas.IDE.CodeInsight.Adapters.EditorContributions;

// Beiträge der Editor-Funktionen zu den Abläufen von Base (#2935): nach geänderten Einstellungen
// (IAtlasAppliesSettings). Mit #2929 übernimmt die Modulklasse des Editor-Moduls diese Rolle. Was zu tun ist,
// reicht Composition.Editor als Methodenreferenzen herein; ein Adapter bindet keine Composition ein. Nur im
// Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Was die Editor-Funktionen beitragen.</summary>
  TAtlasEditorContributionHooks = record
    /// <summary>Nach geänderten Einstellungen.</summary>
    ApplySettings: TProc;
  end;

  TAtlasEditorContributionsAdapter = class(TInterfacedObject, IAtlasAppliesSettings)
  private
    FHooks: TAtlasEditorContributionHooks;
  public
    constructor Create(const AHooks: TAtlasEditorContributionHooks);
    procedure ApplySettings;
  end;

implementation

constructor TAtlasEditorContributionsAdapter.Create(const AHooks: TAtlasEditorContributionHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

procedure TAtlasEditorContributionsAdapter.ApplySettings;
begin
  if Assigned(FHooks.ApplySettings) then
  begin
    FHooks.ApplySettings();
  end;
end;

end.
