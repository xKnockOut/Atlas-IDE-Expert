/// <summary>Hintergrund der Prüfstände am Fenster „Atlas-Issue“: Was hineingeht, sammelt eine Warteschlange, bis der
/// Test es ausführt.</summary>
/// <remarks>Reihenfolge und Zeitpunkt der Antworten bestimmt so der Test. Die Prüfstände der Feldleiste (#2434) und der
/// Stimmen und Reaktionen (#2457) erben davon.</remarks>
unit Atlas.IDE.Tracker.Issues.IssueBench.TestSupport;

interface

uses
  System.SysUtils;

type
  /// <summary>Prüfstand mit Hintergrund auf Abruf.</summary>
  TAtlasIssueBench = class
  private type
    /// <summary>Wartender Hintergrundlauf.</summary>
    TRun = record
      /// <summary>Arbeit im Hintergrund.</summary>
      Work: TProc;
      /// <summary>Danach im Hauptthread.</summary>
      Done: TProc;
    end;
  private
    /// <summary>Wartende Läufe.</summary>
    FRuns: TArray<TRun>;
  protected
    /// <summary>AWork und ADone in die Warteschlange; False, wenn Refuses gesetzt ist.</summary>
    function Enqueue(const AWork, ADone: TProc): Boolean;
    /// <summary>Wartende Läufe verwerfen; sie halten sonst die Steuerung fest.</summary>
    procedure DropRuns;
  public
    /// <summary>Der Hintergrund nimmt nichts an.</summary>
    Refuses: Boolean;
    /// <summary>Ausnahmen, die der Hintergrund gefangen hat.</summary>
    Failures: Integer;
    /// <summary>Den wartenden Lauf AIndex ausführen und melden.</summary>
    procedure RunAt(AIndex: Integer);
    /// <summary>Alle wartenden Läufe ausführen, auch die dabei entstehenden.</summary>
    procedure RunAll;
    /// <summary>Zahl der wartenden Läufe.</summary>
    function Pending: Integer;
  end;

implementation

{ TAtlasIssueBench }

function TAtlasIssueBench.Enqueue(const AWork, ADone: TProc): Boolean;
var
  mRun: TRun;
begin
  Result := not Refuses;
  if Result then
  begin
    mRun.Work := AWork;
    mRun.Done := ADone;
    FRuns := FRuns + [mRun];
  end;
end;

procedure TAtlasIssueBench.DropRuns;
begin
  FRuns := nil;
end;

procedure TAtlasIssueBench.RunAt(AIndex: Integer);
var
  mRun: TRun;
begin
  mRun := FRuns[AIndex];
  Delete(FRuns, AIndex, 1);
  try
    mRun.Work();
  except
    // Wie der Hintergrund des Trackers: Ausnahme fangen, das Ende läuft trotzdem.
    on EInvalidOpException do
    begin
      Inc(Failures);
    end;
  end;
  mRun.Done();
end;

procedure TAtlasIssueBench.RunAll;
begin
  while Pending > 0 do
  begin
    RunAt(0);
  end;
end;

function TAtlasIssueBench.Pending: Integer;
begin
  Result := Length(FRuns);
end;

end.
