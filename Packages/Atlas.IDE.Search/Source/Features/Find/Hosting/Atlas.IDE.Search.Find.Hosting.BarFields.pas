/// <summary>Inhalt der Felder der Suchleiste: vorbereitete Suche hinein, Suche aus den Feldern heraus.</summary>
/// <remarks>
/// Was die Felder der Suchleiste (#877, #878, #893) zeigen, reine VCL: Stand
/// der Leiste (vorbereitete Suche, Stufen, angebotene Bereiche,
/// Einstellungen), die vorbereitete Suche in die Felder (Apply) und die Suche
/// aus den Feldern (Query), Freigaben der Optionen, sichtbare Zeilen
/// (Arrange), Blättern im Verlauf und die Änderungsmeldungen der Felder an den
/// Aufrufer (TAtlasSearchBarEvents). Abgetrennt von der Leiste
/// (TAtlasSearchBar), die Tasten, Knöpfe, Fokus und Hinweiszeile bedient.
/// ItemIndex und Items.Count einer TComboBox fragen ihr Fenster ab (CB_GETCURSEL, CB_GETCOUNT) und legen es dafür
/// an. Ohne übergeordnetes Fenster scheitert das mit EInvalidOperation: Unter Delphi 12 legt die Suche ihre Leiste
/// vor dem Einhängen an (CreateBar setzt Features, dann ordnet Place sie ein); jedes Strg+F scheiterte so, und nach
/// dem dritten Versuch schaltete die Sicherung die Atlas-Suche ab. Ohne Fenster gilt darum der
/// Stand der vorbereiteten Suche; Apply schreibt ihn in die Listen, sobald es eins gibt.</remarks>
unit Atlas.IDE.Search.Find.Hosting.BarFields;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.StdCtrls,
  Atlas.IDE.Search.Find.Hosting.BarParts,
  Atlas.IDE.Search.Find.Contract;

type
  TAtlasSearchBarFields = class
  private
    FParts: TAtlasSearchBarParts;
    FEvents: TAtlasSearchBarEvents;
    FState: TAtlasSearchBarState;
    /// <summary>Gewählter Bereich: aus der Liste, solange sie kein Fenster hat aus der vorbereiteten Suche.
    /// </summary>
    function SelectedScope: TAtlasSearchScope;
    /// <summary>Gewählte Stufe: aus der Liste, ohne Fenster aus der vorbereiteten Suche.</summary>
    function SelectedLevel: Integer;
    /// <summary>Füllt die Auswahl der Bereiche nach Markierung und Freigaben.</summary>
    procedure FillScopes;
    /// <summary>Füllt die Auswahl der Stufen (Routinen um den Cursor) für den Bereich Methode.</summary>
    procedure FillLevels;
  public
    /// <summary>Legt die Felder mit den Ereignissen AEvents an; Bereich zu Beginn ist die Unit.</summary>
    constructor Create(AEvents: TAtlasSearchBarEvents);
    /// <summary>AQuery merken; in die Felder erst mit Apply (braucht ein Fenster).</summary>
    procedure Prepare(const AQuery: TAtlasSearchQuery; const ALevels: TArray<string>; AHasSelection: Boolean);
    /// <summary>Vorbereitete Suche in die Felder (braucht ein Fenster).</summary>
    procedure Apply;
    /// <summary>Stand der Felder als vorbereitete Suche übernehmen und neu anwenden (Bereiche neu aufbauen,
    /// Auswahl beibehalten).</summary>
    procedure Reapply;
    /// <summary>Suche nach den Feldern.</summary>
    function Query: TAtlasSearchQuery;
    /// <summary>Freigaben der Optionen und Sichtbarkeit von Stufe, „.*“ und Maskenfeld.</summary>
    procedure UpdateStates;
    /// <summary>Sichtbarkeit, Freigabe und Hinweis des Schalters „AB“ (#2285).</summary>
    procedure UpdatePreserveCase;
    /// <summary>Sichtbarkeit des Schalters „Wert“ (#2607) und Freigabe der Optionen, die mit ihm nicht gelten.
    /// </summary>
    procedure UpdateValue;
    /// <summary>Zeigt die Leiste das Maskenfeld (#2287)? Mit search.fileMasks und search.multiFile bei einem Bereich
    /// über Dateien.</summary>
    function MasksShown: Boolean;
    /// <summary>Maske aus dem Feld ohne Leerraum am Rand; '' bei unsichtbarem Feld.</summary>
    function MaskText: string;
    /// <summary>Vorgabe (search.fileMasks.default) in ein leeres Maskenfeld.</summary>
    procedure SetDefaultMasks(const AText: string);
    /// <summary>Zeilen nach Einstellungen und Inhalt ein- bzw. ausblenden; liefert die Zahl der sichtbaren.</summary>
    function Arrange: Integer;
    /// <summary>Text eines Felds per Programm setzen, ohne das Blättern im Verlauf zurückzusetzen.</summary>
    procedure SetBoxText(ABox: TComboBox; const AText: string);
    /// <summary>Pfeil hoch/runter im Such- bzw. Ersetzen-Feld: im Verlauf blättern.</summary>
    procedure StepHistory(ABox: TAtlasSearchCombo; AOlder: Boolean);
    /// <summary>OnChange der Such-, Options- und Bereichsfelder.</summary>
    procedure Changed(Sender: TObject);
    /// <summary>OnChange des Ersetzen-Felds.</summary>
    procedure ReplaceChanged(Sender: TObject);
    /// <summary>Verlaufsliste beim Aufklappen füllen.</summary>
    procedure HistoryDropDown(Sender: TObject);
    /// <summary>Name des Bereichs in der Auswahlliste („Unit“, „Projekt“ …).</summary>
    class function ScopeCaption(AScope: TAtlasSearchScope): string; static;
    /// <summary>Freigaben der Leiste.</summary>
    property Features: TAtlasSearchBarFeatures read FState.Features write FState.Features;
    /// <summary>Ist die Ersetzen-Zeile offen?</summary>
    property ReplaceShown: Boolean read FState.ReplaceShown write FState.ReplaceShown;
    /// <summary>Prepare ohne Fenster: Apply folgt in CreateWnd.</summary>
    property Pending: Boolean read FState.Pending;
    /// <summary>Steuerelemente der Leiste; setzt die Leiste nach dem Aufbau.</summary>
    property Parts: TAtlasSearchBarParts read FParts write FParts;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Search.Find.Hosting.Services;

{ TAtlasSearchBarFields }

constructor TAtlasSearchBarFields.Create(AEvents: TAtlasSearchBarEvents);
begin
  inherited Create;
  FEvents := AEvents;
  FState := Default(TAtlasSearchBarState);
  FState.Query.Scope := TAtlasSearchScope.UnitFile;
end;

function TAtlasSearchBarFields.SelectedScope: TAtlasSearchScope;
var
  mIndex: Integer;
begin
  Result := FState.Query.Scope;
  if not FParts.ScopeBox.HandleAllocated then
  begin
    Exit;
  end;
  mIndex := FParts.ScopeBox.ItemIndex;
  if (mIndex >= 0) and (mIndex <= High(FState.Scopes)) then
  begin
    Result := FState.Scopes[mIndex];
  end;
end;

function TAtlasSearchBarFields.SelectedLevel: Integer;
begin
  Result := FState.Query.Level;
  if FParts.LevelBox.HandleAllocated then
  begin
    Result := FParts.LevelBox.ItemIndex;
  end;
end;

procedure TAtlasSearchBarFields.FillScopes;
var
  mScope: TAtlasSearchScope;
  mIndex: Integer;
  mBox: TComboBox;
begin
  mBox := FParts.ScopeBox;
  FState.Scopes := [TAtlasSearchScope.UnitFile, TAtlasSearchScope.Method];
  if FState.HasSelection then
  begin
    FState.Scopes := FState.Scopes + [TAtlasSearchScope.Selection];
  end;
  if FState.Features.MultiFile then
  begin
    FState.Scopes := FState.Scopes + [TAtlasSearchScope.OpenFiles, TAtlasSearchScope.Project,
      TAtlasSearchScope.ProjectGroup];
  end;
  if FState.Features.VcsHistory then
  begin
    FState.Scopes := FState.Scopes + [TAtlasSearchScope.HistoryUnit, TAtlasSearchScope.HistoryProject];
  end;
  mBox.Items.BeginUpdate;
  try
    mBox.Items.Clear;
    for mScope in FState.Scopes do
    begin
      mBox.Items.Add(ScopeCaption(mScope));
    end;
  finally
    mBox.Items.EndUpdate;
  end;
  mBox.ItemIndex := 0;
  for mIndex := 0 to High(FState.Scopes) do
  begin
    if FState.Scopes[mIndex] = FState.Query.Scope then
    begin
      mBox.ItemIndex := mIndex;
    end;
  end;
  FState.Query.Scope := FState.Scopes[mBox.ItemIndex];
end;

procedure TAtlasSearchBarFields.FillLevels;
var
  mLevel: string;
  mBox: TComboBox;
begin
  mBox := FParts.LevelBox;
  mBox.Items.BeginUpdate;
  try
    mBox.Items.Clear;
    for mLevel in FState.Levels do
    begin
      mBox.Items.Add(mLevel);
    end;
  finally
    mBox.Items.EndUpdate;
  end;
  mBox.ItemIndex := -1;
  if Length(FState.Levels) > 0 then
  begin
    mBox.ItemIndex := FState.Query.Level;
    if mBox.ItemIndex < 0 then
    begin
      mBox.ItemIndex := 0;
    end;
  end;
end;

procedure TAtlasSearchBarFields.Prepare(const AQuery: TAtlasSearchQuery; const ALevels: TArray<string>;
  AHasSelection: Boolean);
begin
  FState.Query := AQuery;
  FState.Levels := ALevels;
  FState.HasSelection := AHasSelection;
  FState.Pending := True;
end;

procedure TAtlasSearchBarFields.Apply;
var
  mParts: TAtlasSearchBarParts;
  mQuery: TAtlasSearchQuery;
begin
  mParts := FParts;
  mQuery := FState.Query;
  FState.Pending := False;
  FState.Updating := True;
  try
    mParts.TextEdit.Text := mQuery.Text;
    mParts.CaseBox.Checked := mQuery.Options.CaseSensitive;
    mParts.WholeBox.Checked := mQuery.Options.WholeWord;
    mParts.IdentifierBox.Checked := mQuery.Options.Identifier;
    mParts.RegexBox.Checked := mQuery.Options.Regex and FState.Features.Regex;
    mParts.ValueBox.Checked := mQuery.Options.Value and FState.Features.Value;
    mParts.PreserveCaseBox.Checked := mQuery.Options.PreserveCase;
    // Ohne Masken der Suche bleibt, was im Feld steht (Vorgabe oder früher getippt).
    if mQuery.FileMasks <> '' then
    begin
      mParts.MaskEdit.Text := mQuery.FileMasks;
    end;
    FillScopes;
    FillLevels;
    UpdateStates;
  finally
    FState.Updating := False;
  end;
end;

procedure TAtlasSearchBarFields.Reapply;
begin
  FState.Query := Query;
  Apply;
end;

function TAtlasSearchBarFields.Query: TAtlasSearchQuery;
begin
  Result := FState.Query;
  Result.Text := FParts.TextEdit.Text;
  Result.Options := TAtlasSearchOptions.Create(FParts.CaseBox.Checked, FParts.WholeBox.Checked,
    FParts.IdentifierBox.Checked, FParts.RegexBox.Checked and FState.Features.Regex);
  Result.Options.PreserveCase := FParts.PreserveCaseBox.Checked and FState.Features.PreserveCase;
  // Wert (#2607): ein eigener Modus, die übrigen Optionen gelten dann nicht.
  if FParts.ValueBox.Checked and FState.Features.Value then
  begin
    Result.Options := TAtlasSearchOptions.Create(False, False, False, False);
    Result.Options.PreserveCase := FParts.PreserveCaseBox.Checked and FState.Features.PreserveCase;
    Result.Options.Value := True;
  end;
  Result.Scope := SelectedScope;
  Result.FileMasks := MaskText;
  Result.Level := SelectedLevel;
  if Result.Level < 0 then
  begin
    Result.Level := 0;
  end;
end;

procedure TAtlasSearchBarFields.UpdateStates;
var
  mParts: TAtlasSearchBarParts;
begin
  mParts := FParts;
  // State.Levels sind die Einträge der Stufenliste (Apply füllt sie daraus); Items.Count bräuchte ein Fenster.
  mParts.LevelBox.Visible := (SelectedScope = TAtlasSearchScope.Method) and (Length(FState.Levels) > 0);
  // Bezeichner-Modus ohne Regex kennt nur ganze Bezeichner ohne Rücksicht auf die Schreibweise; mit Regex filtert
  // er nur Kommentare und Strings heraus.
  mParts.CaseBox.Enabled := not mParts.IdentifierBox.Checked or mParts.RegexBox.Checked;
  mParts.WholeBox.Enabled := not mParts.IdentifierBox.Checked or mParts.RegexBox.Checked;
  mParts.RegexBox.Visible := FState.Features.Regex;
  UpdateValue;
  // Bausteinmenüs (#2293) gehören zu „.*“.
  mParts.RegexMenuButton.Visible := FState.Features.Regex;
  mParts.ReplaceMenuButton.Visible := FState.Features.Regex;
  mParts.MaskFrame.Visible := MasksShown;
  UpdatePreserveCase;
end;

procedure TAtlasSearchBarFields.UpdateValue;
var
  mParts: TAtlasSearchBarParts;
  mValue: Boolean;
begin
  mParts := FParts;
  // „Wert“ (#2607) ist ein eigener Modus: Groß/klein, ganzes Wort, Bezeichner und „.*“ gelten dann nicht.
  mParts.ValueBox.Visible := FState.Features.Value;
  mValue := FState.Features.Value and mParts.ValueBox.Checked;
  if mValue then
  begin
    mParts.CaseBox.Enabled := False;
    mParts.WholeBox.Enabled := False;
  end;
  mParts.IdentifierBox.Enabled := not mValue;
  mParts.RegexBox.Enabled := not mValue;
  mParts.RegexMenuButton.Enabled := not mValue;
end;

procedure TAtlasSearchBarFields.UpdatePreserveCase;
var
  mParts: TAtlasSearchBarParts;
begin
  mParts := FParts;
  // „AB“ (#2285) ist wirkungslos, solange „Groß/klein“ gilt: dann passt die Schreibweise ohnehin.
  mParts.PreserveCaseBox.Visible := FState.Features.PreserveCase;
  mParts.PreserveCaseBox.Enabled := not (mParts.CaseBox.Checked and mParts.CaseBox.Enabled);
  if mParts.PreserveCaseBox.Enabled then
  begin
    mParts.PreserveCaseBox.Hint := TAtlasFindStrings.Text(TAtlasFindTextId.SearchPreserveCaseHint);
  end
  else
  begin
    mParts.PreserveCaseBox.Hint := TAtlasFindStrings.Text(TAtlasFindTextId.SearchPreserveCaseOffHint);
  end;
end;

function TAtlasSearchBarFields.MasksShown: Boolean;
begin
  Result := FState.Features.FileMasks and FState.Features.MultiFile and FindLogic.SpansFiles(SelectedScope);
end;

function TAtlasSearchBarFields.MaskText: string;
begin
  Result := '';
  if MasksShown then
  begin
    Result := Trim(FParts.MaskEdit.Text);
  end;
end;

procedure TAtlasSearchBarFields.SetDefaultMasks(const AText: string);
begin
  if Trim(FParts.MaskEdit.Text) = '' then
  begin
    FState.Updating := True;
    try
      FParts.MaskEdit.Text := AText;
    finally
      FState.Updating := False;
    end;
  end;
end;

function TAtlasSearchBarFields.Arrange: Integer;
var
  mParts: TAtlasSearchBarParts;
begin
  mParts := FParts;
  mParts.ToggleButton.Visible := FState.Features.Replace;
  if not FState.Features.Replace then
  begin
    FState.ReplaceShown := False;
  end;
  if FState.ReplaceShown then
  begin
    mParts.ToggleButton.Caption := '▾';
  end
  else
  begin
    mParts.ToggleButton.Caption := '▸';
  end;
  mParts.ReplaceRow.Visible := FState.ReplaceShown;
  mParts.InfoRow.Visible := mParts.InfoLine.HasContent;
  // Reihenfolge der Zeilen festhalten: sichtbar gewordene alTop-Panels ordnen sich nach Top.
  mParts.SearchRow.Top := 0;
  mParts.ReplaceRow.Top := mParts.SearchRow.Height;
  mParts.InfoRow.Top := 2 * mParts.SearchRow.Height;
  mParts.InfoLine.Invalidate;
  Result := 1;
  if mParts.ReplaceRow.Visible then
  begin
    Inc(Result);
  end;
  if mParts.InfoRow.Visible then
  begin
    Inc(Result);
  end;
end;

procedure TAtlasSearchBarFields.SetBoxText(ABox: TComboBox; const AText: string);
begin
  FState.Updating := True;
  try
    ABox.Text := AText;
    ABox.SelectAll;
  finally
    FState.Updating := False;
  end;
end;

procedure TAtlasSearchBarFields.StepHistory(ABox: TAtlasSearchCombo; AOlder: Boolean);
var
  mNext: string;
begin
  if ABox.History = nil then
  begin
    Exit;
  end;
  mNext := ABox.History.Step(ABox.Text, AOlder);
  if mNext = ABox.Text then
  begin
    Exit;
  end;
  // Ohne Updating setzte Changed das Blättern zurück.
  SetBoxText(ABox, mNext);
  // Text per Programm löst OnChange nicht aus: Suche bzw. Vorschau selbst anstoßen.
  if ABox <> FParts.ReplaceEdit then
  begin
    UpdateStates;
    TAtlasCalls.Call(FEvents.OnQueryChanged);
  end
  else
  begin
    TAtlasCalls.Call(FEvents.OnReplaceShown);
  end;
end;

procedure TAtlasSearchBarFields.Changed(Sender: TObject);
begin
  if FState.Updating then
  begin
    Exit;
  end;
  // Von Hand geändert: Blättern im Verlauf beginnt beim nächsten Pfeil von vorn.
  if (Sender = FParts.TextEdit) and (FParts.TextEdit.History <> nil) then
  begin
    FParts.TextEdit.History.Reset;
  end;
  if (Sender = FParts.MaskEdit) and (FParts.MaskEdit.History <> nil) then
  begin
    FParts.MaskEdit.History.Reset;
  end;
  UpdateStates;
  TAtlasCalls.Call(FEvents.OnQueryChanged);
end;

procedure TAtlasSearchBarFields.ReplaceChanged(Sender: TObject);
begin
  if FState.Updating then
  begin
    Exit;
  end;
  if FParts.ReplaceEdit.History <> nil then
  begin
    FParts.ReplaceEdit.History.Reset;
  end;
  TAtlasCalls.Call(FEvents.OnReplaceShown);
end;

procedure TAtlasSearchBarFields.HistoryDropDown(Sender: TObject);
var
  mBox: TAtlasSearchCombo;
  mItem, mText: string;
begin
  if not (Sender is TAtlasSearchCombo) then
  begin
    Exit;
  end;
  mBox := TAtlasSearchCombo(Sender);
  // Liste erst beim Aufklappen füllen (sie braucht ein Fenster); der Text im Feld bleibt.
  mText := mBox.Text;
  FState.Updating := True;
  try
    mBox.Items.BeginUpdate;
    try
      mBox.Items.Clear;
      if mBox.History <> nil then
      begin
        for mItem in mBox.History.Items do
        begin
          mBox.Items.Add(mItem);
        end;
      end;
    finally
      mBox.Items.EndUpdate;
    end;
    mBox.Text := mText;
  finally
    FState.Updating := False;
  end;
end;

class function TAtlasSearchBarFields.ScopeCaption(AScope: TAtlasSearchScope): string;
begin
  case AScope of
    TAtlasSearchScope.Method:
      Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchScopeMethod);
    TAtlasSearchScope.Selection:
      Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchScopeSelection);
    TAtlasSearchScope.OpenFiles:
      Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchScopeOpenFiles);
    TAtlasSearchScope.Project:
      Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchScopeProject);
    TAtlasSearchScope.ProjectGroup:
      Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchScopeProjectGroup);
    TAtlasSearchScope.HistoryUnit:
      Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchScopeHistoryUnit);
    TAtlasSearchScope.HistoryProject:
      Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchScopeHistoryProject);
  else
    Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchScopeUnit);
  end;
end;

end.
