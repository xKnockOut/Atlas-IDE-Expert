/// <summary>Befehl „Texte des Formulars …“ (#728) im Menü „Anordnen“ in der IDE.</summary>
/// <remarks>Liest alle Texte des aktiven Formulars (TAtlasFormTextProps), prüft sie (TAtlasFormTexts mit
/// designer.textTable.checks und .synonyms) und zeigt sie im Dialog. Ein Klick wählt die Komponente im Designer, jede
/// Änderung setzt den Text sofort und ist ein Schritt für „Text rückgängig“. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.FormTexts;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasIdeFormTexts = class(TAtlasIdeDesignerTool)
  private type
    TChange = record
      Component: string;
      Path: string;
      OldText: string;
    end;
  private
    FUndoFile: string;
    FUndo: TArray<TChange>;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    /// <summary>Zeigt die Tabelle der Texte und übernimmt die Änderungen.</summary>
    procedure Execute;
    /// <summary>Lässt sich der letzte Schritt im aktuellen Formular rückgängig machen?</summary>
    function CanUndo: Boolean;
    /// <summary>Letzte Änderung zurücknehmen.</summary>
    procedure Undo;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.IDE.Designer.Forms.Contract.FormTexts,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.TextsDialog,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.KeptForm,
  Atlas.IDE.Designer.Forms.Hosting.FormTextProps;

function Recheck(AContext: TAtlasDesignerContext; const AEntries: TArray<TAtlasTextEntry>): TArray<TAtlasTextEntry>;
var
  mSettings: TAtlasDesignerValues;
begin
  mSettings := TAtlasDesignerSettings.Current;
  Result := AContext.Model.FormTexts.Check(AEntries,
    AContext.Model.FormTexts.ParseChecks(mSettings.DesignerTextTableChecks),
    AContext.Model.FormTexts.ParseSynonyms(mSettings.DesignerTextTableSynonyms));
end;

// Ohne const: wird als TProc<string> übergeben, Delphi verlangt dieselbe Signatur (E2010).
procedure SelectByName(AName: string);
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
begin
  if TAtlasDesignerAccess.Current(mEditor, mRoot) and (TAtlasDesignerAccess.DesignerOf(mEditor) <> nil) then
  begin
    mComponent := mRoot;
    if not SameText(mRoot.Name, AName) then
    begin
      mComponent := mRoot.FindComponent(AName);
    end;
    if mComponent <> nil then
    begin
      TAtlasDesignerAccess.Select(TAtlasDesignerAccess.DesignerOf(mEditor), mRoot, [mComponent]);
    end;
  end;
end;

{ TAtlasIdeFormTexts }

constructor TAtlasIdeFormTexts.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create(AContext, AOnMessage);
end;

procedure TAtlasIdeFormTexts.Execute;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mEntries: TArray<TAtlasTextEntry>;
  mKept: TAtlasDesignerKept;
begin
  if not TAtlasDesignerSettings.Current.DesignerTextTable or not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    (TAtlasDesignerAccess.DesignerOf(mEditor) = nil) then
  begin
    Exit;
  end;
  mEntries := Recheck(Context, TAtlasFormTextProps.Collect(Context, mRoot,
    TAtlasDesignerSettings.Current.DesignerTextTableExcludeProperties));
  if Length(mEntries) = 0 then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTextsNone));
    Exit;
  end;
  if not TPathKeys.Same(FUndoFile, mEditor.FileName) then
  begin
    FUndoFile := mEditor.FileName;
    FUndo := nil;
  end;
  mKept := TAtlasDesignerKept.Take(mEditor, mRoot);
  TAtlasTextsDialog.Execute(Context, mRoot.Name, mEntries, SelectByName,
    function(AIndex: Integer; const AText: string): TArray<TAtlasTextEntry>
    var
      mChange: TChange;
      mComponent: TComponent;
    begin
      // Der Dialog bleibt offen; ist das Formular inzwischen neu geladen, nichts mehr schreiben.
      if not mKept.Holds then
      begin
        Say(TAtlasDesignerKept.LostText);
        Result := mEntries;
        Exit;
      end;
      mComponent := TAtlasDesignerAccess.ComponentNamed(mRoot, mEntries[AIndex].Component);
      mChange.Component := mEntries[AIndex].Component;
      mChange.Path := mEntries[AIndex].Path;
      if (mComponent <> nil) and TAtlasFormTextProps.Read(mComponent, mChange.Path, mChange.OldText) and
        TAtlasFormTextProps.Write(mComponent, mChange.Path, AText) then
      begin
        FUndo := FUndo + [mChange];
        TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
        mEntries[AIndex].Text := AText;
      end;
      Result := Recheck(Context, mEntries);
      mEntries := Result;
    end);
end;

function TAtlasIdeFormTexts.CanUndo: Boolean;
begin
  Result := (Length(FUndo) > 0) and TAtlasDesignerAccess.IsCurrentForm(FUndoFile);
end;

procedure TAtlasIdeFormTexts.Undo;
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mChange: TChange;
begin
  if not CanUndo or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mChange := FUndo[High(FUndo)];
  SetLength(FUndo, Length(FUndo) - 1);
  mComponent := TAtlasDesignerAccess.ComponentNamed(mRoot, mChange.Component);
  if (mComponent <> nil) and TAtlasFormTextProps.Write(mComponent, mChange.Path, mChange.OldText) then
  begin
    if TAtlasDesignerAccess.DesignerOf(mEditor) <> nil then
    begin
      TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
    end;
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerTextsUndone, [mChange.Component + '.' + mChange.Path]));
  end;
end;

end.
