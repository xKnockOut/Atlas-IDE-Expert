/// <summary>Prüfpunkt window.rows für den Selbsttest: Zeilen der größten Liste eines Atlas-Dockfensters.</summary>
/// <remarks>
/// Prüfpunkt window.rows für den Selbsttest (#4381): Das Argument ist die Kennung eines andockbaren Atlas-Fensters
/// (AtlasDocBrowser, AtlasStructure …), der Wert die Zahl der Zeilen seiner größten Liste bzw. seines größten Baums als
/// Text. Damit wartet ein Szenario, bis ein Fenster gefüllt ist, und misst währenddessen mit hang.max. Er gilt für
/// jedes Dockfenster, ohne dass ein Modul etwas anmeldet. Nicht bereit ist er, solange das Fenster nicht zu sehen ist
/// oder keine Liste hat. Wie gezählt wird, reicht die Shell herein. Ohne VCL; nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Adapters.SelfTestWindows;

interface

uses
  Atlas.IDE.Base.Foundation.SelfTest;

const
  /// <summary>Zeilen der größten Liste eines Dockfensters (Zahl als Text).</summary>
  cProbeWindowRows = 'window.rows';

type
  /// <summary>Zählt die Zeilen im Dockfenster AWindow; False, wenn es nicht zu sehen ist oder keine Liste hat.
  /// </summary>
  TAtlasSelfTestCountRows = reference to function(const AWindow: string; out ARows: Integer): Boolean;

  TAtlasSelfTestWindows = class(TInterfacedObject, IAtlasSelfTestSource)
  private
    FCountRows: TAtlasSelfTestCountRows;
    /// <summary>Wert von window.rows; hängt nur von ACount ab, damit die Lesefunktion die Quelle nicht festhält.
    /// </summary>
    class function ReadRows(const ACount: TAtlasSelfTestCountRows; const AWindow: string): TAtlasSelfTestValue; static;
  public
    /// <summary>ACountRows zählt die Zeilen eines Fensters.</summary>
    constructor Create(const ACountRows: TAtlasSelfTestCountRows);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Probes: TArray<TAtlasSelfTestProbe>;
  end;

implementation

uses
  System.SysUtils;

const
  cProbeCaption = 'Rows in the largest list of an Atlas window (argument: identifier of the window)';

{ TAtlasSelfTestWindows }

constructor TAtlasSelfTestWindows.Create(const ACountRows: TAtlasSelfTestCountRows);
begin
  inherited Create;
  FCountRows := ACountRows;
end;

destructor TAtlasSelfTestWindows.Destroy;
begin
  FCountRows := nil;
  inherited Destroy;
end;

class function TAtlasSelfTestWindows.ReadRows(const ACount: TAtlasSelfTestCountRows;
  const AWindow: string): TAtlasSelfTestValue;
var
  mRows: Integer;
begin
  Result := Default(TAtlasSelfTestValue);
  Result.Ready := (AWindow <> '') and Assigned(ACount) and ACount(AWindow, mRows);
  if Result.Ready then
  begin
    Result.Text := IntToStr(mRows);
  end;
end;

function TAtlasSelfTestWindows.Probes: TArray<TAtlasSelfTestProbe>;
var
  mCount: TAtlasSelfTestCountRows;
begin
  mCount := FCountRows;
  Result := nil;
  SetLength(Result, 1);
  Result[0].Id := cProbeWindowRows;
  Result[0].Caption := cProbeCaption;
  Result[0].Read :=
    function(const AArgument: string): TAtlasSelfTestValue
    begin
      Result := ReadRows(mCount, AArgument);
    end;
end;

end.
