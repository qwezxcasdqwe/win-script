@{
    Publishers = @(
        'Yandex'
        'VK'
        'Mail.Ru'
        'Mail.ru'
        'My.com'
        'Kaspersky'
        'AO Kaspersky Lab'
        'Kaspersky Lab'
    )

    DisplayNames = @(
        '*Yandex*'
        '*VK *'
        '*VK_*'
        '*VK Teams*'
        '*VK Messenger*'
        '*VK Play*'
        '*VK Calls*'
        '*Amigo*'
        '*Mail.ru*'
        '*ICQ*'
        '*Kaspersky*'
    )

    # Папки вендоров в Program Files / AppData
    VendorFolders = @(
        'Yandex'
        'Kaspersky Lab'
        'Kaspersky'
        'Amigo'
        'Mail.Ru'
        'Mail.ru'
        'VK'
        'VK Messenger'
        'VK Teams'
        'VK Play'
        'ICQ'
    )

    # Путь .exe должен содержать один из сегментов (защита от ложных срабатываний)
    PathSegments = @(
        '\Yandex\'
        '\YandexBrowser\'
        '\YandexDisk\'
        '\YandexMusic\'
        '\Kaspersky Lab\'
        '\Kaspersky\'
        '\KasperskyLab\'
        '\Amigo\'
        '\Mail.Ru\'
        '\Mail.ru\'
        '\VK Messenger\'
        '\VK Teams\'
        '\VK Play\'
        '\VK\'
        '\ICQ\'
    )
}
