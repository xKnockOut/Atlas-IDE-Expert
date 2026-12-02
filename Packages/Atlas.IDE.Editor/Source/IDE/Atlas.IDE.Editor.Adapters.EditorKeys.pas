unit Atlas.IDE.Editor.Adapters.EditorKeys;

// Tasten der Editorbefehle als IAtlasEditorKeyGroups für die Tastaturbindung in Base (#399, #2935). Die Shell reicht
// das Eintragen der Gruppen (TAtlasEditingKeys, TAtlasNavigationKeys) als Methodenreferenz herein und meldet den
// Adapter mit den Bearbeitungshilfen an und ab. Nur im Hauptthread.

interface

uses
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.EditorKeys;

type
  TAtlasEditorKeysProc = reference to procedure(AGroup: TAtlasEditorKeyGroup; const AKeys: IAtlasEditorKeySink;
    const ASettings: TAtlasPluginSettings);

  TAtlasEditorKeyGroupsAdapter = class(TInterfacedObject, IAtlasEditorKeyGroups)
  private
    FAddKeys: TAtlasEditorKeysProc;
  public
    constructor Create(const AAddKeys: TAtlasEditorKeysProc);
    procedure AddKeys(AGroup: TAtlasEditorKeyGroup; const AKeys: IAtlasEditorKeySink;
      const ASettings: TAtlasPluginSettings);
  end;

implementation

constructor TAtlasEditorKeyGroupsAdapter.Create(const AAddKeys: TAtlasEditorKeysProc);
begin
  inherited Create;
  FAddKeys := AAddKeys;
end;

procedure TAtlasEditorKeyGroupsAdapter.AddKeys(AGroup: TAtlasEditorKeyGroup; const AKeys: IAtlasEditorKeySink;
  const ASettings: TAtlasPluginSettings);
begin
  FAddKeys(AGroup, AKeys, ASettings);
end;

end.
