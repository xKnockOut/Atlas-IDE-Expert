/// <summary>Stand des letzten Laufs für den Leckbericht als Datei.</summary>
/// <remarks>
/// Vergleich mit dem letzten Lauf (#1875): liest und schreibt den Stand (TAtlasLeakHistory) in .atlas-local. Eine
/// fehlende oder nicht lesbare Datei heißt: kein letzter Lauf.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.LeakHistory;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Leaks;

type
  /// <summary>Datei mit dem Stand des letzten Laufs.</summary>
  TAtlasLeakHistoryFile = record
  public
    /// <summary>Stand aus AFileName; leer, wenn die Datei fehlt oder sich nicht lesen lässt; AFileName ist in
    /// jedem Fall seine Datei.</summary>
    class function Read(const AFileName: string): TAtlasLeakHistory; static;
    /// <summary>Schreibt AHistory in seine Datei (FileName) und legt den Ordner an; ohne Dateiname oder
    /// Schreibrecht geschieht nichts.</summary>
    class procedure Write(const AHistory: TAtlasLeakHistory); static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.IDE.Debugger.Debug.Internals.LeakCapture;

{ TAtlasLeakHistoryFile }

class function TAtlasLeakHistoryFile.Read(const AFileName: string): TAtlasLeakHistory;
begin
  Result := Default(TAtlasLeakHistory);
  if (AFileName <> '') and FileExists(AFileName) then
  begin
    try
      Result := TAtlasLeakCaptures.HistoryFromText(TFile.ReadAllText(AFileName, TEncoding.UTF8));
    except
      on EInOutError do
      begin
        Result := Default(TAtlasLeakHistory);
      end;
      on EFileStreamError do
      begin
        Result := Default(TAtlasLeakHistory);
      end;
    end;
  end;
  Result.FileName := AFileName;
end;

class procedure TAtlasLeakHistoryFile.Write(const AHistory: TAtlasLeakHistory);
begin
  if AHistory.FileName = '' then
  begin
    Exit;
  end;
  try
    ForceDirectories(ExtractFileDir(AHistory.FileName));
    TFile.WriteAllText(AHistory.FileName, TAtlasLeakCaptures.HistoryToText(AHistory), TEncoding.UTF8);
  except
    // Ohne schreibbaren Ordner gibt es keinen Vergleich; der Bericht bleibt sichtbar.
    on EInOutError do
    begin
      Exit;
    end;
    on EFileStreamError do
    begin
      Exit;
    end;
  end;
end;

end.
