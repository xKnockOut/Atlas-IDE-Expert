/// <summary>Zugriff auf die globale Einstellungsdatei %APPDATA%\Atlas\settings.json: lesen, schreiben, ganzer
/// Inhalt.</summary>
/// <remarks>
/// Ohne eigenen Zustand: Jeder Aufruf liest oder schreibt die Datei. Base speichert darüber die umgeleiteten
/// Einstellungen des Plugins (TAtlasRoutedSettingsStore), die Module ihre gezielten Änderungen, etwa an den
/// Prüfregeln ohne Projekt (#909). Der Server liest die Datei selbst und beobachtet sie.</remarks>
unit Atlas.Plugin.Files.GlobalSettings;

interface

uses
  Atlas.Plugin.Files.TextFile;

type
  /// <summary>Lesen und Schreiben von %APPDATA%\Atlas\settings.json.</summary>
  TAtlasGlobalSettingsFile = class
  public
    /// <summary>Pfad der globalen Einstellungsdatei; '' ohne %APPDATA%.</summary>
    class function FileName: string; static;
    /// <summary>False, wenn die Datei da, aber nicht lesbar ist; dann wird sie auch nicht geschrieben.</summary>
    class function Load(out AContent: TAtlasTextFileContent): Boolean; static;
    /// <summary>Schreibt AText, wenn er sich von AContent unterscheidet. False, wenn das nicht ging (Schreibrecht,
    /// Sperre): Die Werte gelten dann nur für die Sitzung.</summary>
    class function Save(const AContent: TAtlasTextFileContent; const AText: string): Boolean; static;
    /// <summary>Inhalt der Datei ('' ohne Datei), etwa für Export und Import (#723).</summary>
    class function Text: string; static;
    /// <summary>Schreibt AText als ganzen Inhalt (#723); False, wenn die Datei nicht lesbar oder nicht schreibbar
    /// ist. Danach die Einstellungen speichern, damit die umgeleiteten Plugin-Werte dazukommen.</summary>
    class function SaveText(const AText: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Settings.Layers,
  Atlas.Text.AppData;

{ TAtlasGlobalSettingsFile }

class function TAtlasGlobalSettingsFile.FileName: string;
begin
  Result := TAtlasSettingsFiles.GlobalFile(TAppData.Roaming);
end;

class function TAtlasGlobalSettingsFile.Load(out AContent: TAtlasTextFileContent): Boolean;
begin
  AContent := Default(TAtlasTextFileContent);
  AContent.Encoding := TAtlasTextEncoding.Utf8;
  Result := True;
  try
    if (FileName <> '') and TFile.Exists(FileName) then
    begin
      AContent := TAtlasTextFile.Load(FileName);
    end;
  except
    // Gesperrt oder unlesbar: wie keine Datei für diese Sitzung, aber nicht überschreiben.
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      AContent.Text := '';
      Result := False;
    end;
  end;
end;

class function TAtlasGlobalSettingsFile.Save(const AContent: TAtlasTextFileContent; const AText: string): Boolean;
var
  mContent: TAtlasTextFileContent;
begin
  Result := AText = AContent.Text;
  if (FileName = '') or Result then
  begin
    Exit;
  end;
  mContent := AContent;
  mContent.Text := AText;
  try
    ForceDirectories(ExtractFileDir(FileName));
    TAtlasTextFile.Save(FileName, mContent);
    Result := True;
  except
    // Ohne Schreibrecht oder bei fremder Sperre bleiben die Werte für diese Sitzung bestehen. Ins
    // Protokoll ohne Pfad: Die Meldung von EAtlasTextFileError nennt keinen, andere nur mit Klasse.
    on E: EAtlasTextFileError do
      TAtlasGuard.Log('Einstellungen nicht gespeichert: ' + TAtlasGuard.MessageText(E.Message)); // german-ok: Protokoll
    on E: Exception do
      TAtlasGuard.Log('Einstellungen nicht gespeichert: ' + E.ClassName); // german-ok: Protokoll
  end;
end;

class function TAtlasGlobalSettingsFile.Text: string;
var
  mContent: TAtlasTextFileContent;
begin
  Load(mContent);
  Result := mContent.Text;
end;

class function TAtlasGlobalSettingsFile.SaveText(const AText: string): Boolean;
var
  mContent: TAtlasTextFileContent;
begin
  Result := Load(mContent) and Save(mContent, AText);
end;

end.
