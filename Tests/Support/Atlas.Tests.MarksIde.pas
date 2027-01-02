unit Atlas.Tests.MarksIde;

// IDE-Attrappe der Notizen und Lesezeichen (IAtlasMarksIde) für Tests ohne laufende IDE: Code-Rundgänge (#2551),
// Notizen neu anheften und umziehen (#3334), Lesezeichen samt Seitenfenster (#4449).

interface

uses
  System.SysUtils,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  /// <summary>IDE-Attrappe: aktive Datei fest, Eingaben aus einer Liste; die Palette wählt mit ChooseFirst sofort den
  /// ersten Eintrag, sonst auf Choose; der Notizdialog antwortet mit NoteChoice und NoteText.</summary>
  TTestMarksIde = class(TInterfacedObject, IAtlasMarksIde)
  private
    FOpen: TProc<string>;
    /// <summary>Führt WhileOpen einmal aus.</summary>
    procedure RunWhileOpen;
  public
    FileName: string;
    Line: Integer;
    Answers: TArray<string>;
    Bar: TAtlasTourBarView;
    BarShown: Boolean;
    /// <summary>Die Palette wählt sofort den ersten Eintrag.</summary>
    ChooseFirst: Boolean;
    /// <summary>Einträge der zuletzt gezeigten Palette.</summary>
    Picks: TArray<TAtlasBookmarkPick>;
    /// <summary>Knopf, mit dem der Notizdialog schließt.</summary>
    NoteChoice: TAtlasNoteChoice;
    /// <summary>Eingabe im Notizdialog; '' lässt den Text der Notiz stehen.</summary>
    NoteText: string;
    /// <summary>Im Notizdialog eingegebene Erinnerung; Kind None lässt die der Notiz stehen.</summary>
    NoteRemind: TAtlasNoteRemind;
    /// <summary>Läuft einmal, während Notizdialog bzw. Rückfrage offen ist, wie eine Antwort in deren
    /// Nachrichtenschleife.</summary>
    WhileOpen: TProc;
    /// <summary>Spalte der Schreibmarke (0-basiert).</summary>
    Column: Integer;
    /// <summary>Eingabe für den Namen eines Lesezeichens; '' bricht ab.</summary>
    GivenName: string;
    /// <summary>Zuletzt vorgeschlagener Name.</summary>
    SuggestedName: string;
    /// <summary>Beantwortet Rückfragen mit Nein.</summary>
    Refuse: Boolean;
    /// <summary>Text der letzten Rückfrage.</summary>
    Question: string;
    /// <summary>Gesetzte IDE-Lesezeichen.</summary>
    Marks: TArray<TAtlasIdeBookmarkPos>;
    /// <summary>Nummern, die Atlas bei der IDE entfernt hat.</summary>
    Removed: TArray<Integer>;
    /// <summary>Das Seitenfenster ist angelegt und sichtbar.</summary>
    WindowShown: Boolean;
    /// <summary>ShowWindow scheitert.</summary>
    WindowFails: Boolean;
    /// <summary>Aufrufe an das Seitenfenster in ihrer Reihenfolge („prepare;show;focus;“).</summary>
    WindowLog: string;
    /// <summary>Letzte Füllung des Seitenfensters: Datei vorn, Lesezeichen, Fußzeile und Auswahl.</summary>
    WindowFile: string;
    WindowMarks: TArray<TAtlasBookmarkView>;
    WindowPlace: string;
    WindowSelected: string;
    /// <summary>Datei und Zeile (0-basiert) der aktiven Ansicht setzen.</summary>
    procedure Active(const AFileName: string; ALine: Integer);
    /// <summary>Eintrag AIndex der Palette wählen.</summary>
    procedure Choose(AIndex: Integer);
    function ActiveFile(out AFileName: string; out ALine: Integer): Boolean;
    function ActiveColumn: Integer;
    function AskName(const AFileName: string; ALine: Integer; var AName: string): Boolean;
    function AskNote(const AFileName: string; ALine: Integer; var AAsk: TAtlasNoteAsk): TAtlasNoteChoice;
    function Confirm(const AQuestion: string): Boolean;
    procedure ShowPalette(const APicks: TArray<TAtlasBookmarkPick>; const AOpen: TProc<string>);
    function IdeMarks: TArray<TAtlasIdeBookmarkPos>;
    procedure RemoveIdeMarks(const ANumbers: TArray<Integer>);
    procedure PrepareWindow;
    procedure ReleaseWindow;
    function WindowVisible: Boolean;
    function WindowOpen: Boolean;
    function ShowWindow: Boolean;
    procedure HideWindow;
    procedure DockWindow(ASide: TAtlasActivitySide);
    procedure ThemeWindow;
    procedure FillWindow(const ACurrentFile: string; const AMarks: TArray<TAtlasBookmarkView>;
      const APlace, ASelectId: string);
    procedure FocusWindow;
    function AskText(const ATitle: string; var AText: string): Boolean;
    procedure ShowTourBar(const AView: TAtlasTourBarView; const AOnButton: TProc<TAtlasTourButton>);
    procedure HideTourBar;
  end;

  /// <summary>Dienste von Base für einen Test: ein Projekt und ein Text für jede Datei, die letzte Meldung.</summary>
  TTestMarksHost = class
  public
    /// <summary>Projekt jeder Datei.</summary>
    Project: string;
    /// <summary>Text jeder Datei; '' = Datei fehlt.</summary>
    Text: string;
    /// <summary>Letzte Meldung.</summary>
    Said: string;
    /// <summary>Dienste mit Project, Text und Said.</summary>
    function Base: TAtlasMarksBase;
  end;

implementation

{ TTestMarksHost }

function TTestMarksHost.Base: TAtlasMarksBase;
begin
  Result := Default(TAtlasMarksBase);
  Result.ProjectOf :=
    function(const AFileName: string): string
    begin
      Result := Project;
    end;
  Result.CurrentText :=
    function(AFileName: string): string
    begin
      Result := Text;
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      Said := AText;
    end;
end;

{ TTestMarksIde }

procedure TTestMarksIde.Active(const AFileName: string; ALine: Integer);
begin
  FileName := AFileName;
  Line := ALine;
end;

procedure TTestMarksIde.RunWhileOpen;
var
  mRun: TProc;
begin
  mRun := WhileOpen;
  WhileOpen := nil;
  if Assigned(mRun) then
  begin
    mRun();
  end;
end;

procedure TTestMarksIde.Choose(AIndex: Integer);
begin
  FOpen(Picks[AIndex].Id);
end;

function TTestMarksIde.ActiveFile(out AFileName: string; out ALine: Integer): Boolean;
begin
  AFileName := FileName;
  ALine := Line;
  Result := FileName <> '';
end;

function TTestMarksIde.ActiveColumn: Integer;
begin
  Result := Column;
end;

function TTestMarksIde.AskName(const AFileName: string; ALine: Integer; var AName: string): Boolean;
begin
  SuggestedName := AName;
  Result := GivenName <> '';
  if Result then
  begin
    AName := GivenName;
  end;
end;

function TTestMarksIde.AskNote(const AFileName: string; ALine: Integer; var AAsk: TAtlasNoteAsk): TAtlasNoteChoice;
begin
  RunWhileOpen;
  if NoteText <> '' then
  begin
    AAsk.Text := NoteText;
  end;
  if NoteRemind.Kind <> TAtlasNoteRemindKind.None then
  begin
    AAsk.Remind := NoteRemind;
  end;
  Result := NoteChoice;
end;

function TTestMarksIde.Confirm(const AQuestion: string): Boolean;
begin
  RunWhileOpen;
  Question := AQuestion;
  Result := not Refuse;
end;

procedure TTestMarksIde.ShowPalette(const APicks: TArray<TAtlasBookmarkPick>; const AOpen: TProc<string>);
begin
  Picks := APicks;
  FOpen := AOpen;
  if ChooseFirst and (Length(APicks) > 0) then
  begin
    Choose(0);
  end;
end;

function TTestMarksIde.IdeMarks: TArray<TAtlasIdeBookmarkPos>;
begin
  Result := Marks;
end;

procedure TTestMarksIde.RemoveIdeMarks(const ANumbers: TArray<Integer>);
begin
  Removed := Removed + ANumbers;
end;

procedure TTestMarksIde.PrepareWindow;
begin
  WindowLog := WindowLog + 'prepare;';
end;

procedure TTestMarksIde.ReleaseWindow;
begin
  WindowLog := WindowLog + 'release;';
  WindowShown := False;
end;

function TTestMarksIde.WindowVisible: Boolean;
begin
  Result := WindowShown;
end;

function TTestMarksIde.WindowOpen: Boolean;
begin
  Result := WindowShown;
end;

function TTestMarksIde.ShowWindow: Boolean;
begin
  WindowLog := WindowLog + 'show;';
  WindowShown := not WindowFails;
  Result := WindowShown;
end;

procedure TTestMarksIde.HideWindow;
begin
  WindowLog := WindowLog + 'hide;';
  WindowShown := False;
end;

procedure TTestMarksIde.DockWindow(ASide: TAtlasActivitySide);
begin
end;

procedure TTestMarksIde.ThemeWindow;
begin
  WindowLog := WindowLog + 'theme;';
end;

procedure TTestMarksIde.FillWindow(const ACurrentFile: string; const AMarks: TArray<TAtlasBookmarkView>;
  const APlace, ASelectId: string);
begin
  WindowFile := ACurrentFile;
  WindowMarks := AMarks;
  WindowPlace := APlace;
  WindowSelected := ASelectId;
end;

procedure TTestMarksIde.FocusWindow;
begin
  WindowLog := WindowLog + 'focus;';
end;

function TTestMarksIde.AskText(const ATitle: string; var AText: string): Boolean;
begin
  Result := Length(Answers) > 0;
  if Result then
  begin
    AText := Answers[0];
    Answers := Copy(Answers, 1, MaxInt);
  end;
end;

procedure TTestMarksIde.ShowTourBar(const AView: TAtlasTourBarView; const AOnButton: TProc<TAtlasTourButton>);
begin
  Bar := AView;
  BarShown := True;
end;

procedure TTestMarksIde.HideTourBar;
begin
  BarShown := False;
end;

end.
