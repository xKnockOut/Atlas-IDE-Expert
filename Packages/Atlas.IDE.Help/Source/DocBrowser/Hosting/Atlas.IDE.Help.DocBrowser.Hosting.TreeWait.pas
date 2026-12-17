/// <summary>Frist, wie lange das Fenster „Atlas-Doku“ auf den Baum des aktiven Projekts wartet.</summary>
/// <remarks>
/// Frist des Fensters „Atlas-Doku“ für den Baum (#114): Antwortet der Server "pending" oder mit einem Baum ohne das
/// aktive Projekt, wartet das Fenster höchstens cDeadlineMs (an der Uhr gemessen, ab der ersten solchen Antwort nach
/// einem Projektwechsel bzw. nach dem letzten passenden Baum). Danach meldet es, dass der Server das Projekt nicht
/// kennt, und fragt im Abstand cSlowPollMs weiter. Ohne VCL; die Uhr reicht der Aufrufer herein (Tests).</remarks>
unit Atlas.IDE.Help.DocBrowser.Hosting.TreeWait;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Was das Fenster mit einer Antwort tut: Baum zeigen, „Doku wird geladen …“ lassen und bald wieder
  /// fragen, oder melden, dass der Server das Projekt nicht kennt, und langsam weiterfragen.</summary>
  TAtlasDocTreeWaitStep = (Show, Wait, Unknown);
{$SCOPEDENUMS OFF}

  /// <summary>Uhr in Millisekunden.</summary>
  TAtlasDocTreeClock = TFunc<UInt64>;

  TAtlasDocTreeWait = class
  public const
    /// <summary>So lange wartet das Fenster auf einen Baum mit dem aktiven Projekt.</summary>
    cDeadlineMs = 30000;
    /// <summary>Abstand der Nachfragen nach der Frist.</summary>
    cSlowPollMs = 10000;
  private
    FClock: TAtlasDocTreeClock;
    FWaiting: Boolean;
    FSince: UInt64;
    FUnknown: Boolean;
  public
    /// <summary>AClock nil: TThread.GetTickCount64.</summary>
    constructor Create(const AClock: TAtlasDocTreeClock);
    /// <summary>Projektwechsel: Die Frist beginnt mit der nächsten wartenden Antwort neu.</summary>
    procedure Restart;
    /// <summary>Schritt zur Antwort: APending = Server rechnet noch, ACovers = Baum nennt das aktive Projekt.
    /// </summary>
    function Step(APending, ACovers: Boolean): TAtlasDocTreeWaitStep;
    /// <summary>Lieferte der letzte Step Unknown (Meldung steht)? Restart und ein passender Baum löschen es.
    /// </summary>
    property Unknown: Boolean read FUnknown;
  end;

implementation

uses
  System.Classes;

function TickClock: TAtlasDocTreeClock;
begin
  Result :=
    function: UInt64
    begin
      Result := TThread.GetTickCount64;
    end;
end;

{ TAtlasDocTreeWait }

constructor TAtlasDocTreeWait.Create(const AClock: TAtlasDocTreeClock);
begin
  inherited Create;
  FClock := AClock;
  if not Assigned(FClock) then
  begin
    FClock := TickClock();
  end;
end;

procedure TAtlasDocTreeWait.Restart;
begin
  FWaiting := False;
  FUnknown := False;
end;

function TAtlasDocTreeWait.Step(APending, ACovers: Boolean): TAtlasDocTreeWaitStep;
var
  mNow: UInt64;
begin
  if ACovers and not APending then
  begin
    FWaiting := False;
    FUnknown := False;
    Exit(TAtlasDocTreeWaitStep.Show);
  end;
  mNow := FClock();
  if not FWaiting then
  begin
    FWaiting := True;
    FSince := mNow;
  end;
  FUnknown := mNow - FSince >= cDeadlineMs;
  if not FUnknown then
  begin
    Exit(TAtlasDocTreeWaitStep.Wait);
  end;
  Result := TAtlasDocTreeWaitStep.Unknown;

end;

end.
