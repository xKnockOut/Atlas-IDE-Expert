/// <summary>Weg zu einem Datenflussbefund im Editor: Marken der Schritte und Leiste oben im Editorfenster.</summary>
/// <remarks>
/// Weg zu einem Datenflussbefund im Editor (#2574): Steht die Schreibmarke auf einem Befund mit Weg oder wählt
/// „Pfad zeigen“ im Hover ihn, zeigt der Editor die Schritte als Marken ①②③ (TAtlasPathPaint, im Zeichner der
/// Befunde) und oben im Editorfenster die Leiste „◀ Schritt n von m ▶ ✕“ (TAtlasIdePathBar): ◀ und ▶ springen zu
/// den Zeilen der Schritte, ✕ und Esc blenden den Weg aus. Was wann erscheint, entscheidet TAtlasPathTrace
/// (Atlas.Plugin.Problems.PathTrace, ohne IDE testbar); hier laufen der Takt (Follow, vom Takt des Controllers
/// gerufen), die Leiste und die Sprünge. Mit problems.findingPath aus erscheint nichts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Platform.Problems.PathTrace;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Problems.PathTrace;

type
  /// <summary>Befunde an einer Stelle (0-basiert) einer Datei; der Controller reicht seinen Speicher so weiter.
  /// </summary>
  TAtlasPathProblemsAt = reference to function(const AFileName: string; ALine, ACharacter: Integer):
    TArray<TAtlasProblem>;

  TAtlasIdePathTrace = class
  public
    /// <summary>Zeigt der Editor gerade einen Weg?</summary>
    class function Showing: Boolean; static;
    /// <summary>Marken des Wegs in der Zeile ALine (0-basiert, Zeile des geprüften Stands) von AFileName; nil ohne
    /// Weg.</summary>
    class function MarksOnLine(const AFileName: string; ALine: Integer): TArray<TAtlasPathMark>; static;
    /// <summary>Folgt der Schreibmarke im obersten Editor; der Takt des Controllers ruft es.</summary>
    class procedure Follow(const AProblemsAt: TAtlasPathProblemsAt); static;
    /// <summary>„Pfad zeigen“ (Hover): zeigt den Weg von AProblem im obersten Editor, bleibt bis ✕ oder Esc und
    /// springt zum ersten Schritt.</summary>
    class procedure Show(const AProblem: TAtlasProblem); static;
    /// <summary>Weg und Leiste abbauen (Entladen).</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.IDE.Base.Platform.Problems.PathBar,
  Atlas.IDE.Base.Platform.Problems.PathBarHost;

var
  GTrace: TAtlasPathTrace;
  GBar: TAtlasIdePathBar;

procedure ButtonPressed(AButton: TAtlasPathBarButton); forward;

/// <summary>Weg und Leiste, beim ersten Gebrauch angelegt.</summary>
function Trace: TAtlasPathTrace;
begin
  if GTrace = nil then
  begin
    GTrace := TAtlasPathTrace.Create;
  end;
  Result := GTrace;
end;

function Bar: TAtlasIdePathBar;
begin
  if GBar = nil then
  begin
    GBar := TAtlasIdePathBar.Create;
  end;
  Result := GBar;
end;

/// <summary>Stand der Leiste zum gezeigten Schritt.</summary>
function ViewOf(ATrace: TAtlasPathTrace): TAtlasPathBarView;
begin
  Result := Default(TAtlasPathBarView);
  Result.Step := ATrace.Step + 1;
  Result.Count := ATrace.Count;
  Result.Text := ATrace.Current.Message;
  Result.CanPrevious := ATrace.CanPrevious;
  Result.CanNext := ATrace.CanNext;
end;

/// <summary>Leiste und Marken dem Weg anpassen: Leiste zeigen bzw. entfernen, den Editor neu zeichnen.</summary>
procedure Present;
begin
  if Trace.Active then
  begin
    Bar.Show(ViewOf(Trace), ButtonPressed);
  end
  else if GBar <> nil then
  begin
    GBar.Hide;
  end;
  TAtlasIdeEditorRefresh.InvalidateCurrent;
end;

/// <summary>Springt zur Stelle des gezeigten Schritts.</summary>
procedure GoToStep;
var
  mStep: TAtlasProblemStep;
begin
  mStep := Trace.Current;
  TAtlasIdeNavigation.GoToLocation(Trace.StepFileName(Trace.Step), mStep.Line, mStep.Character);
end;

procedure ButtonPressed(AButton: TAtlasPathBarButton);
var
  mMoved: Boolean;
begin
  mMoved := False;
  case AButton of
    TAtlasPathBarButton.Previous:
      mMoved := Trace.Previous;
    TAtlasPathBarButton.Next:
      mMoved := Trace.Next;
  else
    Trace.Stop;
  end;
  Present;
  if mMoved then
  begin
    GoToStep;
  end;
end;

{ TAtlasIdePathTrace }

class function TAtlasIdePathTrace.Showing: Boolean;
begin
  Result := (GTrace <> nil) and GTrace.Active;
end;

class function TAtlasIdePathTrace.MarksOnLine(const AFileName: string; ALine: Integer): TArray<TAtlasPathMark>;
begin
  Result := nil;
  if Showing then
  begin
    Result := GTrace.MarksOnLine(AFileName, ALine);
  end;
end;

class procedure TAtlasIdePathTrace.Follow(const AProblemsAt: TAtlasPathProblemsAt);
var
  mView: IOTAEditView;
  mFileName: string;
  mLine: Integer;
  mAtCaret: TArray<TAtlasProblem>;
  mEnabled: Boolean;
begin
  mEnabled := TAtlasSettings.CurrentRef.ProblemsFindingPath;
  // Ohne Weg und ohne Schalter gibt es nichts zu tun, auch keinen Zugriff auf den Editor.
  if not mEnabled and not Showing then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.TopSourceView;
  mFileName := TAtlasEditorBuffer.TopFileName;
  if (mView = nil) or (mFileName = '') then
  begin
    Exit;
  end;
  // CursorPos ist 1-basiert.
  mLine := mView.CursorPos.Line - 1;
  mAtCaret := nil;
  if mEnabled and Assigned(AProblemsAt) then
  begin
    mAtCaret := AProblemsAt(mFileName, mLine, mView.CursorPos.Col - 1);
  end;
  if Trace.Follow(mFileName, mLine, mAtCaret, mEnabled) <> TAtlasPathFollow.Unchanged then
  begin
    Present;
  end;
end;

class procedure TAtlasIdePathTrace.Show(const AProblem: TAtlasProblem);
begin
  Trace.Start(TAtlasEditorBuffer.TopFileName, AProblem, True);
  if Trace.Active then
  begin
    Present;
    GoToStep;
  end;
end;

class procedure TAtlasIdePathTrace.Release;
begin
  FreeAndNil(GBar);
  FreeAndNil(GTrace);
end;

end.
