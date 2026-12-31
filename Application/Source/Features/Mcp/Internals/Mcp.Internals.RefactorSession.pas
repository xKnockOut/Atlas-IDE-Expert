/// <summary>Ein Aufruf von refactor: Datei öffnen, Umbau über den Host ausführen, Datei schließen (#2150).</summary>
/// <remarks>
/// Der Host hält Code-Aktionen und Befehle des Servers (IMcpRefactorHost); Auswahl, Vorschau und Schreiben stehen in
/// Mcp.Internals.RefactorTools.</remarks>
unit Mcp.Internals.RefactorSession;

interface

uses
  Mcp.Contract.Refactor,
  Mcp.Internals.EditTools,
  Mcp.Internals.RefactorTools;

type
  /// <summary>Führt refactor für eine Datei aus.</summary>
  TMcpRefactorSession = class
  public
    /// <summary>Öffnet ARequest.FileName mit dem Text aus AEdit.ReadText bei AHost und führt ARequest aus. EMcpToolError,
    /// wenn die Datei nicht lesbar ist oder (mit ARequest.Kind) noch Merge-Konflikte enthält.</summary>
    class function Run(AEdit: TMcpEditTools; const AHost: IMcpRefactorHost; const ARequest: TMcpRefactorRequest): string;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.ConflictGuard,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.References,
  Mcp.Contract.Errors;

type
{$SCOPEDENUMS ON}
  TRefactorSessionText = (IsNotReadable);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TRefactorSessionText] of TAtlasText = (
    (De: '%s ist nicht lesbar'; En: '%s is not readable'));

/// <summary>AHost als Quelle der Umbauten; eigene Routine, damit die anonymen Methoden nur AHost einfangen.</summary>
function SourceOf(const AHost: IMcpRefactorHost): TMcpRefactorSource;
var
  mHost: IMcpRefactorHost;
begin
  mHost := AHost;
  Result := Default(TMcpRefactorSource);
  Result.Actions :=
    function(const AFileName: string; const ARange: TTextRange): TJSONArray
    begin
      Result := mHost.Actions(AFileName, ARange);
    end;
  Result.Execute :=
    function(const ACommand: string; const AArguments: TJSONArray): TJSONValue
    begin
      Result := mHost.Execute(ACommand, AArguments);
    end;
end;

{ TMcpRefactorSession }

class function TMcpRefactorSession.Run(AEdit: TMcpEditTools; const AHost: IMcpRefactorHost;
  const ARequest: TMcpRefactorRequest): string;
var
  mRead: TReferenceReadText;
  mText, mReason: string;
begin
  mRead := AEdit.ReadText;
  if not mRead(ARequest.FileName, mText) then
  begin
    raise EMcpToolError.CreateFmt(cTexts[TRefactorSessionText.IsNotReadable].Text, [ARequest.FileName]);
  end;
  // Vor der Suche: Am Konflikt fehlen die Umbauten, sonst hieße die Meldung „Kein Umbau an dieser Stelle“.
  if (ARequest.Kind <> '') and TConflictGuard.Blocks(mText, mReason) then
  begin
    raise EMcpToolError.Create(mReason);
  end;
  AHost.Open(ARequest.FileName, mText);
  try
    Result := TMcpRefactorTools.Run(AEdit, SourceOf(AHost), ARequest);
  finally
    AHost.Close(ARequest.FileName);
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.RefactorSession', cTexts);

end.
