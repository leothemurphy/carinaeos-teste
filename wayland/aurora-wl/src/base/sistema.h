// CarinaeOS — Sistema: o que o ambiente precisa de saber do sistema
// (ecrã principal, configuração do shell, janela ativa) e de fazer (painéis, fundo, correr comandos)
// VERSÃO WAYLAND (aurora-wl): fala com a Gravidade-wl pelo carinae-shell-v1 (wl/gestor.h), sem X11.
// A interface para o QML é a mesma da Aurora X11, para o QML servir aos dois.
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QJSValue>
#include <QObject>
#include <QPointer>
#include <QQmlEngine>
#include <QScreen>
#include <QVariantMap>
#include <QWindow>
#include <QtQml/qqmlregistration.h>


class QFileSystemWatcher;
class QTimer;

class Sistema : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QScreen *ecraPrincipal READ ecraPrincipal NOTIFY ecraPrincipalChanged)
    // para o QML: o índice em Qt.application.screens e o nome do ecrã principal
    Q_PROPERTY(int indicePrincipal READ indicePrincipal NOTIFY ecraPrincipalChanged)
    Q_PROPERTY(QString nomePrincipal READ nomePrincipal NOTIFY ecraPrincipalChanged)
    Q_PROPERTY(QVariantMap shell READ shell NOTIFY shellChanged)
    Q_PROPERTY(QString tituloAtivo READ tituloAtivo NOTIFY ativaChanged)
    Q_PROPERTY(QString nomeAppAtiva READ nomeAppAtiva NOTIFY ativaChanged)
    Q_PROPERTY(QString iconeAppAtiva READ iconeAppAtiva NOTIFY ativaChanged)
    Q_PROPERTY(QString casa READ casa CONSTANT)
    // o nome de quem está na sessão (o nome completo da conta, ou o login) e a sua foto
    Q_PROPERTY(QString nomeUtilizador READ nomeUtilizador CONSTANT)
    Q_PROPERTY(QString fotoUtilizador READ fotoUtilizador CONSTANT)
    Q_PROPERTY(QString pastaQml READ pastaQml CONSTANT)
    // Alt+Tab da Gravidade (_CARINAE_ALTERNAR): as janelas pela ordem e a escolhida
    Q_PROPERTY(bool alternando READ alternando NOTIFY alternarChanged)
    Q_PROPERTY(QVariantList alternarJanelas READ alternarJanelas NOTIFY alternarChanged)
    Q_PROPERTY(int alternarIndice READ alternarIndice NOTIFY alternarChanged)
    // áreas de trabalho da Gravidade (_NET_CURRENT_DESKTOP / _NET_NUMBER_OF_DESKTOPS), a contar do 0
    Q_PROPERTY(int area READ area NOTIFY areasChanged)
    Q_PROPERTY(int numAreas READ numAreas NOTIFY areasChanged)
    // a Gravidade a arrastar uma janela com Shift: [zona realçada (-1 nenhuma), x, y, largura, altura da área útil]
    // do monitor; vazio quando as zonas não estão à vista
    Q_PROPERTY(QVariantList zonas READ zonas NOTIFY zonasChanged)
public:
    static Sistema *instancia();
    static Sistema *create(QQmlEngine *, QJSEngine *);

    QScreen *ecraPrincipal() const;
    int indicePrincipal() const;
    QString nomePrincipal() const { QScreen *s = ecraPrincipal(); return s ? s->name() : QString(); }
    QVariantMap shell() const { return m_shell; }
    QString tituloAtivo() const { return m_titulo; }
    QString nomeAppAtiva() const { return m_nomeApp; }
    QString iconeAppAtiva() const { return m_iconeApp; }
    QString casa() const;
    QString nomeUtilizador() const;
    QString fotoUtilizador() const;
    QString pastaQml() const { return m_pastaQml; }
    bool alternando() const { return !m_alternar.isEmpty(); }
    QVariantList alternarJanelas() const { return m_alternar; }
    int alternarIndice() const { return m_alternarIndice; }
    int area() const { return m_area; }
    int numAreas() const { return m_numAreas; }
    QVariantList zonas() const { return m_zonas; }
    // muda já de área (sem animação: a animação é o QML que a faz antes de chamar isto)
    Q_INVOKABLE void irParaArea(int n);
    // quantas áreas há (a Gravidade leva as janelas das que saem para a última)
    Q_INVOKABLE void definirNumAreas(int n);
    // apaga a área n (qualquer uma): as janelas dela passam para a anterior, as de baixo sobem uma
    Q_INVOKABLE void apagarArea(int n);
    // leva a janela ativa para outra área
    Q_INVOKABLE void levarAtivaParaArea(int n);
    // "aurora --enviar area-acima|area-abaixo|levar-acima|levar-abaixo|area N": o QML anima e muda
    Q_INVOKABLE void pedirArea(const QString &como) { Q_EMIT areaPedida(como); }
    void setPastaQml(const QString &p) { m_pastaQml = p; }

    // 1 = em cima, 2 = em baixo (como Types.TopEdge/BottomEdge: 3 e 4 também servem)
    Q_INVOKABLE void tornarPainel(QWindow *janela, int borda, int reserva);
    Q_INVOKABLE void reservar(QWindow *janela, int borda, int reserva);
    Q_INVOKABLE void tornarFundo(QWindow *janela);
    Q_INVOKABLE void executar(const QString &comando);
    Q_INVOKABLE QString lerTexto(const QString &caminho) const;
    // grava (de forma atómica: nunca fica meio escrito) um ficheiro de texto; cria a pasta se faltar
    Q_INVOKABLE bool gravarTexto(const QString &caminho, const QString &texto);
    Q_INVOKABLE void abrirAplicativo(const QString &id);
    // mostrar a área de trabalho / voltar a mostrar as janelas (_NET_SHOWING_DESKTOP)
    Q_INVOKABLE void alternarMesa();
    // dá o teclado a uma janela nossa (o Launchpad), mesmo que o gestor de janelas não o faça
    Q_INVOKABLE void focarTeclado(QWindow *janela);
    // passa ao papel de parede seguinte da lista da central de ajustes
    Q_INVOKABLE void papelSeguinte();
    // corre um comando sem bloquear e chama depois(saida, codigo) com o que ele escreveu
    Q_INVOKABLE void correr(const QString &comando, const QJSValue &depois);
    // as janelas dos aplicativos na área de trabalho atual, de cima para baixo (para a Visão geral)
    Q_INVOKABLE QVariantList janelasAbertas() const;
    // traz uma janela para a frente (e tira-a de minimizada)
    Q_INVOKABLE void ativarJanela(qulonglong id);
    // {id, titulo, nomeApp, icone} de uma janela
    Q_INVOKABLE QVariantMap infoJanela(qulonglong id) const;

    void pedirTarefa(int n) { Q_EMIT ativarTarefa(n); }
    void pedirDesligar(const QString &opcao) { Q_EMIT desligarPedido(opcao); }

Q_SIGNALS:
    void ecraPrincipalChanged();
    void shellChanged();
    void ativaChanged();
    void ativarTarefa(int n);
    void desligarPedido(const QString &opcao);          // o botão de ligar / "aurora --enviar desligar": o ecrã de desligar
    void alternarChanged();
    void cantoAtivado();                // o rato encostou ao canto superior esquerdo (Supernova › canto)
    void cursorAgitado(int x, int y);   // o rato foi agitado (Supernova › agitar para achar o cursor)
    void cursorMoveu(int x, int y);     // posição do rato, enquanto o cursor grande está à vista
    void areasChanged();
    void zonasChanged();
    void areaPedida(const QString &como);

private:
    explicit Sistema(QObject *parent = nullptr);
    void lerShell();
    void lerAtiva();
    void lerAlternar();
    void lerAreas();
    void lerZonas();
    QVariantList m_zonas;
    int m_area = 0, m_numAreas = 1;
    void vigiarRato();
    void ratoTique();
    QVariantMap m_shell;
    QVariantList m_alternar;
    int m_alternarIndice = 0;
    QTimer *m_rato = nullptr;
    bool m_noCanto = false;
    qint64 m_cantoDesde = 0, m_ultimoAgito = 0;
    QList<QPair<qint64, int>> m_rastro;     // (tempo, x) dos últimos movimentos
    int m_seguirAte = 0;                    // tiques em que ainda se manda cursorMoveu
public:
    Q_INVOKABLE void seguirCursor(int ms) { m_seguirAte = ms / 30; vigiarRato(); }
    // luz noturna e brilho: a gama de cada cor e o brilho (1.0 = normal), em todos os monitores (Gravidade-wl)
    Q_INVOKABLE void definirTela(double vermelho, double verde, double azul, double brilho);
private:
    QString m_titulo, m_nomeApp, m_iconeApp;
    quint32 m_ativa = 0;
    QFileSystemWatcher *m_vigia = nullptr;
    qint64 m_dataPrincipal = -1;
    qint64 m_dataShell = 0;
    QString m_pastaQml;
};

class KWindowSystem : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool isPlatformX11 READ x11 CONSTANT)
    Q_PROPERTY(bool isPlatformWayland READ wayland CONSTANT)
public:
    using QObject::QObject;
    bool x11() const { return false; }
    bool wayland() const { return true; }
};
