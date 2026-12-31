/// <summary>Liste, in der die Komposition des Editors die Befehle für Palette und Tasten sammelt.</summary>
/// <remarks>Gefüllt von EditorPalette und PaletteEditing (#2935); Base bekommt sie über IAtlasCommandSource.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.CommandList;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Befehle der Editor-Funktionen in der Reihenfolge, in der die Palette sie bei Gleichstand zeigt.
  /// </summary>
  TAtlasEditorCommandList = record
  private
    FItems: TArray<TAtlasModuleCommand>;
  public
    /// <summary>Befehl AId mit dem Text ATextId; immer sichtbar.</summary>
    procedure Add(const AId: string; ATextId: TAtlasTextId; const ARun: TProc); overload;
    /// <summary>Wie oben; nur sichtbar, solange AVisible True liefert (#520).</summary>
    procedure Add(const AId: string; ATextId: TAtlasTextId; const ARun: TProc; const AVisible: TFunc<Boolean>);
      overload;
    /// <summary>Befehl AId mit dem Text ACaption (Texte des Moduls); nur sichtbar, solange AVisible True liefert.
    /// </summary>
    procedure AddText(const AId, ACaption: string; const ARun: TProc; const AVisible: TFunc<Boolean>);
    /// <summary>Gesammelte Befehle in der Reihenfolge des Hinzufügens.</summary>
    function Items: TArray<TAtlasModuleCommand>;
  end;

implementation

{ TAtlasEditorCommandList }

procedure TAtlasEditorCommandList.Add(const AId: string; ATextId: TAtlasTextId; const ARun: TProc);
begin
  Add(AId, ATextId, ARun, nil);
end;

procedure TAtlasEditorCommandList.Add(const AId: string; ATextId: TAtlasTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>);
begin
  AddText(AId, TAtlasStrings.Text(ATextId), ARun, AVisible);
end;

procedure TAtlasEditorCommandList.AddText(const AId, ACaption: string; const ARun: TProc;
  const AVisible: TFunc<Boolean>);
var
  mCommand: TAtlasModuleCommand;
begin
  mCommand := Default(TAtlasModuleCommand);
  mCommand.Id := AId;
  mCommand.Caption := ACaption;
  mCommand.Run := ARun;
  mCommand.Visible := AVisible;
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)] := mCommand;
end;

function TAtlasEditorCommandList.Items: TArray<TAtlasModuleCommand>;
begin
  Result := FItems;
end;

end.
