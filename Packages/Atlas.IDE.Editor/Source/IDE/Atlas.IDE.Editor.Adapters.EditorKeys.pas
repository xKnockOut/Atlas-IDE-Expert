/// <summary>Tasten der Editorbefehle als IAtlasEditorKeyGroups für die Tastaturbindung in Base.</summary>
/// <remarks>
/// Tasten der Editorbefehle als IAtlasEditorKeyGroups für die Tastaturbindung in Base (#399, #2935). Die Shell reicht
/// das Eintragen der Gruppen (TAtlasEditingKeys, TAtlasNavigationKeys) als Methodenreferenz herein und meldet den
/// Adapter mit den Bearbeitungshilfen an und ab. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Adapters.EditorKeys;

interface

uses
  Atlas.IDE.Base.Foundation.EditorKeys;

type
  TAtlasEditorKeysProc = reference to procedure(AGroup: TAtlasEditorKeyGroup; const AKeys: IAtlasEditorKeySink);

  TAtlasEditorKeyGroupsAdapter = class(TInterfacedObject, IAtlasEditorKeyGroups)
  private
    FAddKeys: TAtlasEditorKeysProc;
  public
    /// <summary>Adapter über AAddKeys, das die Tasten einer Gruppe einträgt.</summary>
    constructor Create(const AAddKeys: TAtlasEditorKeysProc);
    /// <inheritdoc/>
    procedure AddKeys(AGroup: TAtlasEditorKeyGroup; const AKeys: IAtlasEditorKeySink);
  end;

implementation

constructor TAtlasEditorKeyGroupsAdapter.Create(const AAddKeys: TAtlasEditorKeysProc);
begin
  inherited Create;
  FAddKeys := AAddKeys;
end;

procedure TAtlasEditorKeyGroupsAdapter.AddKeys(AGroup: TAtlasEditorKeyGroup; const AKeys: IAtlasEditorKeySink);
begin
  FAddKeys(AGroup, AKeys);
end;

end.
