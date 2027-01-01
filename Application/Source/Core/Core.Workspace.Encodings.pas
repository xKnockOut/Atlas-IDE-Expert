/// <summary>Hinweis auf gemischte Kodierungen der Projektdateien, ins Protokoll und einmal je Sitzung im
/// Editor.</summary>
/// <remarks>
/// Host-Rolle Core: Hinweis auf gemischte Kodierungen der Projektdateien (#121), ins Protokoll und einmal je
/// Sitzung als Meldung im Editor.</remarks>
unit Core.Workspace.Encodings;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Documents.Contract;

type
  TCoreEncodingReport = class
  private
    FName: string;
    FRoot: string;
    FLogger: ILogger;
    FTransport: IJsonRpcTransport;
    FIndex: ISymbolIndex;
    FEncodings: IFileEncodings;
    /// <summary>Hinweis schon im Editor gezeigt; einmal je Sitzung.</summary>
    FShown: Boolean;
    /// <summary>Kodierungen der Dateien AFiles samt Include-Dateien.</summary>
    function Survey(const AFiles: TArray<string>): TEncodingSurvey;
    /// <summary>Zeigt AText einmal je Sitzung als Meldung im Editor.</summary>
    procedure Show(const AText: string);
  public
    /// <summary>Hinweis für den Arbeitsbereich AName unter ARoot; Meldungen über ATransport, Include-Dateien aus
    /// AIndex.</summary>
    constructor Create(const AName, ARoot: string; const ALogger: ILogger; const ATransport: IJsonRpcTransport;
      const AIndex: ISymbolIndex; const AEncodings: IFileEncodings);
    /// <summary>Erhebt die Kodierungen von AFiles, ihren Formularen und Include-Dateien; binäre Formulare zählt
    /// die Erhebung nicht. Im Index-Thread.</summary>
    procedure Report(const AFiles: TArray<string>);
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Messages,
  Atlas.Text.LogMarks,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts,
  System.Generics.Collections;

type
{$SCOPEDENUMS ON}
  TWorkspaceEncodingText = (Mixed);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TWorkspaceEncodingText] of TAtlasText = (
    (De: 'Gemischte Kodierungen im Projekt %s: %s. Beim Schreiben behält jede Datei ihre Kodierung.';
    En: 'Mixed encodings in project %s: %s. When writing, each file keeps its encoding.'));

type
  /// <summary>Jede Datei einmal in die Erhebung.</summary>
  TSurveyFiles = class
  private
    FSeen: TDictionary<string, Boolean>;
    FSurvey: TEncodingSurvey;
  public
    constructor Create(AAnsiCodePage: Integer);
    destructor Destroy; override;
    procedure Add(const AFileName: string);
    property Survey: TEncodingSurvey read FSurvey;
  end;

{ TSurveyFiles }

constructor TSurveyFiles.Create(AAnsiCodePage: Integer);
begin
  inherited Create;
  FSeen := TDictionary<string, Boolean>.Create;
  FSurvey := Default(TEncodingSurvey);
  FSurvey.AnsiCodePage := AAnsiCodePage;
end;

destructor TSurveyFiles.Destroy;
begin
  FSeen.Free;
  inherited;
end;

procedure TSurveyFiles.Add(const AFileName: string);
begin
  if FSeen.ContainsKey(TPathKeys.KeyOf(AFileName)) or not FileExists(AFileName) then
  begin
    Exit;
  end;
  FSeen.Add(TPathKeys.KeyOf(AFileName), True);
  // Über TFileEncoding: teilt Löschen, damit das Plugin die Unit währenddessen ersetzen kann.
  FSurvey.Add(TFileEncoding.ReadAllBytes(AFileName));
end;

{ TCoreEncodingReport }

constructor TCoreEncodingReport.Create(const AName, ARoot: string; const ALogger: ILogger;
  const ATransport: IJsonRpcTransport; const AIndex: ISymbolIndex; const AEncodings: IFileEncodings);
begin
  inherited Create;
  FName := AName;
  FRoot := ARoot;
  FLogger := ALogger;
  FTransport := ATransport;
  FIndex := AIndex;
  FEncodings := AEncodings;
end;

function TCoreEncodingReport.Survey(const AFiles: TArray<string>): TEncodingSurvey;
var
  mFiles: TSurveyFiles;
  mFileName, mInclude: string;
  mUnit: TUnitIndex;
begin
  mFiles := TSurveyFiles.Create(TFileEncoding.CodePageFor(TPath.Combine(FRoot, 'x.pas'), FEncodings));
  try
    for mFileName in AFiles do
    begin
      mFiles.Add(mFileName);
      mFiles.Add(ChangeFileExt(mFileName, '.dfm'));
      mFiles.Add(ChangeFileExt(mFileName, '.fmx'));
      if FIndex.FindFile(mFileName, mUnit) then
      begin
        for mInclude in mUnit.Includes do
        begin
          mFiles.Add(mInclude);
        end;
      end;
    end;
    Result := mFiles.Survey;
  finally
    mFiles.Free;
  end;
end;

procedure TCoreEncodingReport.Show(const AText: string);
var
  mParams: TJSONObject;
  mNotification: TJSONObject;
begin
  // Das Protokoll sieht im Editor kaum jemand: einmal als Meldung zeigen.
  if FShown or (FTransport = nil) then
  begin
    Exit;
  end;
  FShown := True;
  mParams := TJSONObject.Create;
  mParams.AddPair('type', TJSONNumber.Create(2));
  mParams.AddPair('message', AText);
  mNotification := TJsonRpcMessages.Notification('window/showMessage', mParams);
  try
    FTransport.WriteMessage(mNotification);
  finally
    mNotification.Free;
  end;
end;

procedure TCoreEncodingReport.Report(const AFiles: TArray<string>);
var
  mSurvey: TEncodingSurvey;
  mText: string;
begin
  mSurvey := Survey(AFiles);
  if not mSurvey.IsMixed then
  begin
    FLogger.Debug(Format('Kodierungen im Projekt %s: %s', [TLogMarks.Name(FName), mSurvey.Describe]));

    Exit;
  end;
  mText := cTexts[TWorkspaceEncodingText.Mixed].Fmt([TLogMarks.Name(FName), mSurvey.Describe]);
  FLogger.Warning(mText);
  Show(TLogMarks.Plain(mText));
end;

initialization
  TAtlasTextTables.Add('Core.Workspace.Encodings', cTexts);

end.
