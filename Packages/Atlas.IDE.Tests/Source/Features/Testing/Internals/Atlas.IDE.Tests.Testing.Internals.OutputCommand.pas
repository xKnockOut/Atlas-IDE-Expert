/// <summary>Unterbau der Befehle, die den Server im Hintergrund fragen und in die Meldungsansicht schreiben.</summary>
/// <remarks>
/// Gemeinsamer Unterbau der Befehle, die den Server im Hintergrund fragen und die Antwort in die Meldungsansicht
/// schreiben („Ungetestete Methoden des Projekts“, #1783, „Was läuft durch diesen Test?“, #2627): die Ausgabe, den
/// Scope des Moduls und der Stand, an dem eine späte Antwort erkennt, dass der Befehl gegangen ist (Regel 3: nach dem
/// Abmelden erreicht nichts mehr das Modul).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.OutputCommand;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.Output,
  Atlas.IDE.Tests.Testing.Internals.CoveredByMarks;

type
  /// <summary>Lebt, solange der Befehl lebt; die Antwort prüft es. Busy: eine Anfrage läuft.</summary>
  TAtlasOutputCommandState = class(TInterfacedObject)
  private
    FAlive: Boolean;
    FBusy: Boolean;
  public
    /// <summary>Lebt der Befehl noch (Modul angemeldet)?</summary>
    property Alive: Boolean read FAlive write FAlive;
    /// <summary>Wartet der Befehl auf eine Antwort?</summary>
    property Busy: Boolean read FBusy write FBusy;
  end;

  TAtlasIdeOutputCommand = class
  protected
    FOutput: TAtlasIdeTestsOutput;
    FScopeOf: TAtlasCoveredByScopeFunc;
    FState: TAtlasOutputCommandState;
    FStateRef: IInterface;
    /// <summary>Abbruch der Anfrage, wenn der Befehl geht; eigene Routine, damit die Referenz nur AState einfängt.
    /// </summary>
    class function CancelledFor(const AState: IInterface): TFunc<Boolean>; static;
    /// <summary>Lebt der Befehl noch? AState ist FStateRef, in der Antwort der Anfrage gehalten.</summary>
    class function IsAlive(const AState: IInterface): Boolean; static;
  public
    /// <summary>AOutput gehört dem Aufrufer und lebt länger; AScopeOf liefert den Scope des Moduls.</summary>
    constructor Create(AOutput: TAtlasIdeTestsOutput; const AScopeOf: TAtlasCoveredByScopeFunc);
    destructor Destroy; override;
  end;

implementation

{ TAtlasIdeOutputCommand }

constructor TAtlasIdeOutputCommand.Create(AOutput: TAtlasIdeTestsOutput; const AScopeOf: TAtlasCoveredByScopeFunc);
begin
  inherited Create;
  FOutput := AOutput;
  FScopeOf := AScopeOf;
  FState := TAtlasOutputCommandState.Create;
  FState.Alive := True;
  FStateRef := FState;
end;

destructor TAtlasIdeOutputCommand.Destroy;
begin
  if FState <> nil then
  begin
    FState.Alive := False;
  end;
  FStateRef := nil;
  FScopeOf := nil;
  inherited Destroy;
end;

class function TAtlasIdeOutputCommand.IsAlive(const AState: IInterface): Boolean;
begin
  Result := TAtlasOutputCommandState(AState as TObject).Alive;
end;

class function TAtlasIdeOutputCommand.CancelledFor(const AState: IInterface): TFunc<Boolean>;
var
  mState: IInterface;
begin
  mState := AState;
  Result :=
    function: Boolean
    begin
      Result := not IsAlive(mState);
    end;
end;

end.
