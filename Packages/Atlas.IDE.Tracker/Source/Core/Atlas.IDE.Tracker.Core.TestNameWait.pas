/// <summary>Aktionen, die die Namen aller Testmethoden brauchen, warten hier auf das Lesen der Testunits.</summary>
/// <remarks>
/// Die Testunits liest das Modul Tests im Hintergrund (IAtlasTestCatalog.TryAllMethods); wer die Namen braucht, fragt
/// im Takt. Der Hauptthread steht dabei nie (#4348). Kommen die Namen nicht rechtzeitig, läuft die Aktion ohne sie
/// weiter. Den Takt gibt der Besitzer. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Core.TestNameWait;

interface

type
  /// <summary>Liefert die Namen aller Testmethoden; False, solange sie noch gelesen werden.</summary>
  TAtlasTestNamesRead = reference to function(out ANames: TArray<string>): Boolean;
  /// <summary>Aktion mit den Namen aller Testmethoden; ohne Namen leer.</summary>
  TAtlasTestNamesThen = reference to procedure(const ANames: TArray<string>);

  /// <summary>Wartende Aktionen in ihrer Reihenfolge; jede läuft genau einmal.</summary>
  TAtlasTestNameWait = class
  private
    FRead: TAtlasTestNamesRead;
    FLimit: Integer;
    FTicks: Integer;
    FPending: TArray<TAtlasTestNamesThen>;
    /// <summary>Alle wartenden Aktionen mit ANames ausführen.</summary>
    procedure RunAll(const ANames: TArray<string>);
  public
    /// <summary>Fragt ARead nach den Namen und gibt nach ALimit vergeblichen Takten auf.</summary>
    constructor Create(const ARead: TAtlasTestNamesRead; ALimit: Integer);
    /// <summary>AThen ausführen, sobald die Namen da sind. False: Die Aktion wartet, der Besitzer ruft Tick.</summary>
    function Run(const AThen: TAtlasTestNamesThen): Boolean;
    /// <summary>Ein Takt. False: Es wartet noch etwas.</summary>
    function Tick: Boolean;
    /// <summary>Wartende Aktionen verwerfen.</summary>
    procedure Cancel;
  end;

implementation

{ TAtlasTestNameWait }

constructor TAtlasTestNameWait.Create(const ARead: TAtlasTestNamesRead; ALimit: Integer);
begin
  inherited Create;
  FRead := ARead;
  FLimit := ALimit;
end;

procedure TAtlasTestNameWait.RunAll(const ANames: TArray<string>);
var
  mPending: TArray<TAtlasTestNamesThen>;
  mThen: TAtlasTestNamesThen;
begin
  // Zuerst leeren: Eine Aktion darf selbst wieder fragen.
  mPending := FPending;
  Cancel;
  for mThen in mPending do
  begin
    mThen(ANames);
  end;
end;

function TAtlasTestNameWait.Run(const AThen: TAtlasTestNamesThen): Boolean;
var
  mNames: TArray<string>;
begin
  SetLength(FPending, Length(FPending) + 1);
  FPending[High(FPending)] := AThen;
  Result := FRead(mNames);
  if Result then
  begin
    RunAll(mNames);
  end;
end;

function TAtlasTestNameWait.Tick: Boolean;
var
  mNames: TArray<string>;
begin
  Result := Length(FPending) = 0;
  if Result then
  begin
    Exit;
  end;
  Inc(FTicks);
  Result := FRead(mNames) or (FTicks >= FLimit);
  if Result then
  begin
    RunAll(mNames);
  end;
end;

procedure TAtlasTestNameWait.Cancel;
begin
  FPending := nil;
  FTicks := 0;
end;

end.
