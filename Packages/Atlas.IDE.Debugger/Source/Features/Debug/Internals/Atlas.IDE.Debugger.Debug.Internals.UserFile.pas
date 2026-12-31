/// <summary>Datei des Benutzers unter %LOCALAPPDATA%\Atlas, die eine gesperrte Datei nicht überschreibt.</summary>
/// <remarks>
/// Gemeinsame Ablage der Teile des Debuggers, die sich etwas je Projekt merken. Lesen und Schreiben übernimmt
/// TAtlasDataFile (atomar, unbrauchbare Datei als .defekt daneben, Protokoll ohne Pfad). War die Datei beim Laden
/// gesperrt, beginnt der Aufrufer leer, und Save schreibt nichts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.UserFile;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Dialogs;

type
  /// <summary>Setzt IAtlasDebugUserFile um.</summary>
  TAtlasDebugUserFile = class(TInterfacedObject, IAtlasDebugUserFile)
  private
    FFileName: string;
    FWritable: Boolean;
  public
    /// <summary>Datei AFileName im Ordner AFolder; liest noch nichts.</summary>
    constructor Create(const AFolder, AFileName: string);
    /// <summary>%LOCALAPPDATA%\Atlas.</summary>
    class function UserFolder: string; static;
    /// <inheritdoc/>
    procedure Load(const AWhat: string; const ARead: TAtlasDebugFileRead);
    /// <inheritdoc/>
    function Writable: Boolean;
    /// <inheritdoc/>
    procedure Save(const AWhat, AText: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.Text.AppData;

/// <summary>ARead als Leser für TAtlasDataFile (eigener Typ dort).</summary>
function ParserOf(const ARead: TAtlasDebugFileRead): TAtlasDataParse;
begin
  Result :=
    function(const AText: string): Boolean
    begin
      Result := ARead(AText);
    end;
end;

{ TAtlasDebugUserFile }

constructor TAtlasDebugUserFile.Create(const AFolder, AFileName: string);
begin
  inherited Create;
  FFileName := TPath.Combine(AFolder, AFileName);
end;

class function TAtlasDebugUserFile.UserFolder: string;
begin
  Result := TPath.Combine(TAppData.Local, 'Atlas');
end;

procedure TAtlasDebugUserFile.Load(const AWhat: string; const ARead: TAtlasDebugFileRead);
begin
  FWritable := TAtlasDataFile.Writable(TAtlasDataFile.Load(FFileName, AWhat, ParserOf(ARead)));
end;

function TAtlasDebugUserFile.Writable: Boolean;
begin
  Result := FWritable;
end;

procedure TAtlasDebugUserFile.Save(const AWhat, AText: string);
begin
  if not FWritable then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(FFileName, AText);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(AWhat, E);
  end;
end;

end.
