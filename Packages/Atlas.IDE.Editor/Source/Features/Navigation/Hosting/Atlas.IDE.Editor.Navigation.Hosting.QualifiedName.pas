/// <summary>Qualifizierter Name des Symbols am Cursor (#128), für die Zwischenablage und andere Module.</summary>
/// <remarks>
/// Fragt atlas.server.qualifiedName mit dem abgeglichenen Text des oberen Editors. Meldungen nur als Zeile in der
/// Meldungsansicht, nie als Dialog. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Navigation.Hosting.QualifiedName;

interface

uses
  Atlas.ToolsApi.Editor.CommandView;

type
  /// <summary>Qualifizierter Name am Cursor des oberen Editors.</summary>
  TAtlasIdeQualifiedName = class
  private
    FView: TAtlasEditorCommandView;
    /// <summary>Qualifizierter Name am Cursor; False mit Meldung ohne Server oder Editor, True mit AName = ''
    /// ohne Symbol.</summary>
    function Fetch(AWithParameters: Boolean; out AName: string): Boolean;
  public
    /// <summary>AView: Sitzung, Meldungszeile und obere Ansicht.</summary>
    constructor Create(const AView: TAtlasEditorCommandView);
    /// <summary>Namen in die Zwischenablage kopieren und melden, mit Parametern, wenn AWithParameters.</summary>
    procedure CopyToClipboard(AWithParameters: Boolean);
    /// <summary>Name ohne Parameter; False mit Meldung ohne Server oder Editor, False ohne Symbol.</summary>
    function Here(out AName: string): Boolean;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.JSON,
  Vcl.Clipbrd,
  ToolsAPI,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Navigation.Hosting.Texts;

const
  // Der Befehl kann projektweit arbeiten.
  cCommandTimeoutMs = 30000;
  cQualifiedNameCommand = 'atlas.server.qualifiedName';

{ TAtlasIdeQualifiedName }

constructor TAtlasIdeQualifiedName.Create(const AView: TAtlasEditorCommandView);
begin
  inherited Create;
  FView := AView;
end;

function TAtlasIdeQualifiedName.Fetch(AWithParameters: Boolean; out AName: string): Boolean;
var
  mView: IOTAEditView;
  mFileName, mArguments: string;
  mLines: TArray<string>;
  mSelection: TLspRange;
  mValues: TJSONArray;
  mAnswer: TJSONValue;
begin
  AName := '';
  Result := False;
  if not FView.Current(mView, mFileName, mLines, mSelection) then
  begin
    Exit;
  end;
  mValues := TJSONArray.Create;
  try
    mValues.Add(TLspSession.PathToUri(mFileName));
    mValues.AddElement(TJSONObject.Create.AddPair('line', TJSONNumber.Create(mSelection.StartPos.Line))
      .AddPair('character', TJSONNumber.Create(mSelection.StartPos.Character)));
    mValues.AddElement(TJSONBool.Create(AWithParameters));
    mArguments := mValues.ToJSON;
  finally
    mValues.Free;
  end;
  try
    mAnswer := FView.Session.RunCommand(cQualifiedNameCommand, mArguments, cCommandTimeoutMs);
  except
    on E: ELspClientError do
    begin
      FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
      Exit;
    end;
  end;
  try
    if mAnswer is TJSONString then
    begin
      AName := mAnswer.Value;
    end;
    Result := True;
  finally
    mAnswer.Free;
  end;
end;

procedure TAtlasIdeQualifiedName.CopyToClipboard(AWithParameters: Boolean);
var
  mName: string;
begin
  if not Fetch(AWithParameters, mName) then
  begin
    Exit;
  end;
  if mName = '' then
  begin
    FView.Say(TAtlasStrings.Text(TAtlasTextId.ResultsNothing));
    Exit;
  end;
  Clipboard.AsText := mName;
  FView.Say(TAtlasNavigationTexts.Fmt(TAtlasNavigationTextId.QualifiedNameCopied, [mName]));
end;

function TAtlasIdeQualifiedName.Here(out AName: string): Boolean;
begin
  Result := Fetch(False, AName) and (AName <> '');
end;

end.
