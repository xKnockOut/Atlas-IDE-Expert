/// <summary>Ablage der gemessenen Builds für die Kosten einer Änderung in der Datei change-cost.json.</summary>
/// <remarks>
/// Kosten der tatsächlichen Änderung (#2636): liest und schreibt den JSON-Text der Messungen im Datenordner von Atlas
/// (in der IDE %LOCALAPPDATA%\Atlas). Lässt sich die Datei nicht schreiben, steht das im Protokoll; der Build läuft
/// weiter.</remarks>
unit Atlas.IDE.Build.ChangeCost.Providers.MeasureFile;

interface

uses
  Atlas.IDE.Build.ChangeCost.Contract;

type
  TAtlasChangeCostMeasureFile = class(TInterfacedObject, IAtlasChangeCostMeasureFile)
  private
    FFileName: string;
  public
    /// <summary>Ablage im Ordner AFolder; der Ordner entsteht beim ersten Schreiben.</summary>
    constructor Create(const AFolder: string);
    /// <inheritdoc/>
    function TryRead(out AJson: string): Boolean;
    /// <inheritdoc/>
    procedure Write(const AJson: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile;

const
  cFileName = 'change-cost.json';
  cProtocolName = 'Kosten einer Änderung'; // german-ok Protokoll

{ TAtlasChangeCostMeasureFile }

constructor TAtlasChangeCostMeasureFile.Create(const AFolder: string);
begin
  inherited Create;
  FFileName := TPath.Combine(AFolder, cFileName);
end;

function TAtlasChangeCostMeasureFile.TryRead(out AJson: string): Boolean;
begin
  Result := TAtlasDataFile.TryRead(FFileName, AJson);
end;

procedure TAtlasChangeCostMeasureFile.Write(const AJson: string);
begin
  try
    TAtlasDataFile.Write(FFileName, AJson);
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(cProtocolName, E);
    end;
  end;
end;

end.
