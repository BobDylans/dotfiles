function dsh-restart --description '重启后台 dsh web，等端口应答'
    systemctl --user restart dsh-web.service
    or return 1

    # 401 也算应答：说明 HTTP 服务已在监听
    for i in (seq 20)
        curl -s -o /dev/null --max-time 2 http://127.0.0.1:3080/
        and echo "dsh web 已重启：http://127.0.0.1:3080/"
        and return 0
        sleep 1
    end

    echo "dsh web 已重启，但 20 秒内没应答（journalctl --user -u dsh-web.service）"
    return 1
end
