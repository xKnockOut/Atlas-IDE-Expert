/// <summary>Ort der Schreibmarke für die Code-Vorlagen: Unit, Klasse, Methode, Präfixe und Benutzer vom
/// Server.</summary>
/// <remarks>
/// Setzt IAtlasTemplatePlace um (#2656): fragt für den oberen Editor atlas.server.templateContext mit kurzer
/// Wartezeit. Ohne Editor, Server oder Antwort bleiben die Werte leer; die Vorlage bricht nicht ab. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Editor.Templates.Hosting.Place;

interface

uses
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Templates.Contract;

type
  /// <summary>Laufende Sitzung; nil ohne.</summary>
  TAtlasTemplateSessionFunc = reference to function: TLspSession;

  /// <summary>Ort der Schreibmarke im oberen Editor.</summary>
  TAtlasIdeTemplatePlace = class(TInterfacedObject, IAtlasTemplatePlace)
  private const
    /// <summary>Die IDE wartet beim Einsetzen der Vorlage: nur kurz auf den Server.</summary>
    cTimeoutMs = 3000;
  private
    FRules: IAtlasTemplateRules;
    FSession: TAtlasTemplateSessionFunc;
  public
    /// <summary>ARules baut Anfrage und liest Antwort, ASession liefert die laufende Sitzung.</summary>
    constructor Create(const ARules: IAtlasTemplateRules; const ASession: TAtlasTemplateSessionFunc);
    /// <inheritdoc/>
    procedure Read(var AValues: TAtlasTemplateValues);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Math,
  ToolsAPI,
  Atlas.Text.Lines,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Buffer;

{ TAtlasIdeTemplatePlace }

constructor TAtlasIdeTemplatePlace.Create(const ARules: IAtlasTemplateRules;
  const ASession: TAtlasTemplateSessionFunc);
begin
  inherited Create;
  FRules := ARules;
  FSession := ASession;
end;

procedure TAtlasIdeTemplatePlace.Read(var AValues: TAtlasTemplateValues);
var
  mSession: TLspSession;
  mView: IOTAEditView;
  mFileName, mText, mCaretLine: string;
  mLines: TArray<string>;
  mCursor: TOTAEditPos;
  mLine, mCharacter: Integer;
  mAnswer: TJSONValue;
begin
  mView := TAtlasEditorBuffer.TopSourceView;
  if mView = nil then
  begin
    Exit;
  end;
  mFileName := mView.Buffer.FileName;
  AValues.UnitName := ChangeFileExt(ExtractFileName(mFileName), '');
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  if mSession = nil then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mLines := TTextLines.SplitLines(mText);
  mCursor := mView.CursorPos;
  mLine := mCursor.Line - 1;
  mCaretLine := '';
  if (mLine >= 0) and (mLine < Length(mLines)) then
  begin
    mCaretLine := mLines[mLine];
  end;
  mCharacter := Min(TLspSession.ColumnToIndex(mCaretLine, mCursor.Col, TAtlasEditorBuffer.TabWidth(mView.Buffer)),
    Length(mCaretLine));
  try
    mSession.Sync(mFileName, mText);
    mAnswer := mSession.RunCommand(cAtlasTemplateContextCommand,
      FRules.Arguments(TLspSession.PathToUri(mFileName), mLine, mCharacter), cTimeoutMs);
    try
      FRules.ReadAnswer(mAnswer, AValues);
    finally
      mAnswer.Free;
    end;
  except
    on E: ELspClientError do
    begin
      // Ohne Antwort bleiben Ort, Präfixe und Benutzer leer; die Vorlage läuft weiter.
      TAtlasGuard.Log('atlas.server.templateContext: ' + TAtlasGuard.ErrorText(E));
    end;
  end;
end;

end.
