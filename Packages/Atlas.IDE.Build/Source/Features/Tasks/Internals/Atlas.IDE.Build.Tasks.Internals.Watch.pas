/// <summary>Beobachtet den Prozess einer Projektaufgabe: Ausgabe lesen, Abbruch und Zeitlimit.</summary>
/// <remarks>
/// Ablauf ohne Windows-API (#4557): Wie gelesen, gewartet und beendet wird, legt die Ableitung fest
/// (Atlas.IDE.Build.Tasks.Providers.Process).
/// - Nach jedem gelesenen Block kommen Prozessende, Abbruch und Zeitlimit an die Reihe. So endet auch eine Aufgabe,
///   die schneller schreibt, als Atlas liest.
/// - Der Rest nach dem Ende ist begrenzt: Ein Kindprozess, der weiterschreibt, hält den Lauf nicht auf.</remarks>
unit Atlas.IDE.Build.Tasks.Internals.Watch;

interface

uses
  Atlas.IDE.Build.Tasks.Contract;

type
  /// <summary>Beobachtung eines Laufs; die Ableitung verbindet sie mit dem Prozess.</summary>
  TAtlasTaskWatch = class abstract
  public const
    /// <summary>Takt in ms, wenn keine Ausgabe anliegt.</summary>
    cSliceMs = 10;
    /// <summary>So viele Blöcke liest Run nach dem Ende höchstens noch; mehr, als in die Pipe passt.</summary>
    cRestBlocks = 16;
  protected
    /// <summary>Liest höchstens einen Block der anliegenden Ausgabe und gibt ihn weiter, ohne zu warten; False, wenn
    /// nichts anliegt.</summary>
    function ReadBlock: Boolean; virtual; abstract;
    /// <summary>Wartet höchstens AWaitMs auf das Ende des Prozesses; True, wenn er zu Ende ist.</summary>
    function Ended(AWaitMs: Cardinal): Boolean; virtual; abstract;
    /// <summary>Soll der Lauf abgebrochen werden?</summary>
    function Cancelled: Boolean; virtual; abstract;
    /// <summary>Beendet den Prozess und seine Kindprozesse.</summary>
    procedure Stop; virtual; abstract;
    /// <summary>Jetzt in ms (monoton).</summary>
    function TickMs: UInt64; virtual;
  public
    /// <summary>Liest, bis der Prozess endet, abgebrochen wird oder ATimeoutSec abläuft (0 = ohne Zeitlimit); danach
    /// den Rest der Ausgabe.</summary>
    function Run(ATimeoutSec: Integer): TAtlasTaskOutcome;
  end;

implementation

uses
  System.Classes;

const
  cMsPerSecond = 1000;

{ TAtlasTaskWatch }

function TAtlasTaskWatch.TickMs: UInt64;
begin
  Result := TThread.GetTickCount64;
end;

function TAtlasTaskWatch.Run(ATimeoutSec: Integer): TAtlasTaskOutcome;
const
  // Lag Ausgabe an, geht es ohne Pause weiter.
  cWaits: array[Boolean] of Cardinal = (cSliceMs, 0);
var
  mDeadline: UInt64;
  mRest: Integer;
begin
  Result := TAtlasTaskOutcome.Finished;
  mDeadline := High(UInt64);
  if ATimeoutSec > 0 then
  begin
    mDeadline := TickMs + UInt64(ATimeoutSec) * cMsPerSecond;
  end;
  repeat
    // Je Runde ein Block: Danach zählen Ende, Abbruch und Zeitlimit auch bei endloser Ausgabe.
    if Ended(cWaits[ReadBlock]) then
    begin
      Break;
    end;
    if Cancelled then
    begin
      Result := TAtlasTaskOutcome.Cancelled;
    end
    else if TickMs >= mDeadline then
    begin
      Result := TAtlasTaskOutcome.TimedOut;
    end;
  until Result <> TAtlasTaskOutcome.Finished;
  if Result <> TAtlasTaskOutcome.Finished then
  begin
    Stop;
  end;
  mRest := cRestBlocks;
  while (mRest > 0) and ReadBlock do
  begin
    Dec(mRest);
  end;
end;

end.
