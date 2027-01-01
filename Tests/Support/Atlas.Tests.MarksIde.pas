unit Atlas.Tests.MarksIde;

// IDE-Attrappe der Notizen und Lesezeichen (IAtlasMarksIde) für Tests ohne laufende IDE: Code-Rundgänge (#2551),
// Notizen neu anheften und umziehen (#3334).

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
  Result := 0;
end;

function TTestMarksIde.AskName(const AFileName: string; ALine: Integer; var AName: string): Boolean;
begin
  Result := False;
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
  Result := True;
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
  Result := nil;
end;

procedure TTestMarksIde.RemoveIdeMarks(const ANumbers: TArray<Integer>);
begin
end;

procedure TTestMarksIde.PrepareWindow;
begin
end;

procedure TTestMarksIde.ReleaseWindow;
begin
end;

function TTestMarksIde.WindowVisible: Boolean;
begin
  Result := False;
end;

function TTestMarksIde.WindowOpen: Boolean;
begin
  Result := False;
end;

function TTestMarksIde.ShowWindow: Boolean;
begin
  Result := False;
end;

procedure TTestMarksIde.HideWindow;
begin
end;

procedure TTestMarksIde.DockWindow(ASide: TAtlasActivitySide);
begin
end;

procedure TTestMarksIde.ThemeWindow;
begin
end;

procedure TTestMarksIde.FillWindow(const ACurrentFile: string; const AMarks: TArray<TAtlasBookmarkView>;
  const APlace, ASelectId: string);
begin
end;

procedure TTestMarksIde.FocusWindow;
begin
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
