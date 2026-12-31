/// <summary>Abfrage der Versionskonstanten beim Server für den Release-Wächter.</summary>
/// <remarks>
/// Abfrage der Versionskonstanten beim Server (#2642); welche Version daraus folgt, entscheidet
/// Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseVersion.
/// - Serverbefehl atlas.server.constantValue über die laufende Sitzung (Argument: der Pfad der Konstanten, Antwort
///   found/value/error). Ohne Sitzung gibt es keine Abfrage; Atlas startet den Server dafür nicht. Zeitlimit
///   cTimeoutMs, danach gilt die Version als nicht bestimmbar (der Build wartet nicht länger).
/// - Der Tag kommt nicht von hier, sondern aus dem Stand der Versionsverwaltung in der Projekt-Zusammenfassung.
/// </remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseConstant;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  /// <summary>Frage nach dem Wert einer Konstanten an den Server und seine Antwort.</summary>
  TAtlasReleaseConstant = class(TInterfacedObject, IAtlasReleaseConstant)
  public const
    cCommand = 'atlas.server.constantValue';
    cTimeoutMs = 3000;
  private
    FSession: TFunc<TLspSession>;
  public
    /// <summary>ASession liefert die laufende Sitzung oder nil; gefragt wird sie bei jeder Abfrage neu.</summary>
    constructor Create(const ASession: TFunc<TLspSession>);
    /// <summary>Liest die Antwort des Servers: True mit AValue bei found, sonst AError (auch bei unlesbarer
    /// Antwort).</summary>
    class function ConstantOfAnswer(const AAnswer: TJSONValue; out AValue, AError: string): Boolean; static;
    /// <inheritdoc/>
    function Lookup: TAtlasVersionConstantFunc;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json;

constructor TAtlasReleaseConstant.Create(const ASession: TFunc<TLspSession>);
begin
  inherited Create;
  FSession := ASession;
end;

class function TAtlasReleaseConstant.ConstantOfAnswer(const AAnswer: TJSONValue; out AValue,
  AError: string): Boolean;
var
  mObject: TJSONObject;
  mFound: Boolean;
begin
  AValue := '';
  AError := '';
  Result := False;
  mObject := TJsonRead.AsObject(AAnswer);
  if (mObject = nil) or not mObject.TryGetValue<Boolean>('found', mFound) then
  begin
    Exit;
  end;
  if mFound then
  begin
    AValue := TJsonRead.Text(mObject, 'value');
    Result := AValue <> '';
  end
  else
  begin
    AError := TJsonRead.Text(mObject, 'error');
  end;
end;

function TAtlasReleaseConstant.Lookup: TAtlasVersionConstantFunc;
var
  mSession: TLspSession;
begin
  Result := nil;
  mSession := FSession();
  if mSession = nil then
  begin
    Exit;
  end;
  Result :=
    function(const APath: string; out AValue, AError: string): Boolean
    var
      mArguments: TJSONArray;
      mAnswer: TJSONValue;
    begin
      AValue := '';
      AError := '';
      Result := False;
      mArguments := TJSONArray.Create;
      mArguments.Add(APath);
      try
        // Der Befehl übernimmt die Argumente; die Antwort gehört dem Aufrufer.
        mAnswer := mSession.ExecuteCommand(cCommand, mArguments, cTimeoutMs);
        try
          Result := ConstantOfAnswer(mAnswer, AValue, AError);
        finally
          mAnswer.Free;
        end;
      except
        // Zeitlimit oder Server weg: die Version gilt als nicht bestimmbar, der Build läuft (#493).
        on E: ELspClientError do
          AError := E.Message;
      end;
    end;
end;

end.
